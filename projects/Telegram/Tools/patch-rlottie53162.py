#!/usr/bin/env python3
"""Apply the measured morph-path budget fix to the exact pinned source copy."""
from pathlib import Path
import sys
root=Path(sys.argv[1])/'src/lottie'
changes={
'lottiemodel.h': (
'''class Path : public Shape {
public:
    Path() : Shape(Object::Type::Path) {}

public:
    Property<PathData> mShape;
};''',
'''class Path : public Shape {
public:
    Path() : Shape(Object::Type::Path) {}

public:
    Property<PathData> mShape;
    // Maximum stored endpoint size, computed once at parse time.
    size_t mRenderPointCost{1};
};'''),
'lottieparser.cpp': (
'''    obj->setStatic(obj->mShape.isStatic());

    return obj;
}''',
'''    obj->setStatic(obj->mShape.isStatic());
    const auto &shape = obj->mShape;
    if (shape.isStatic()) {
        obj->mRenderPointCost = std::max<size_t>(1, shape.value().mPoints.size());
    } else {
        // PathData::lerp cannot produce more points than either endpoint.
        // Charge the maximum over *all* frames, once per parsed path.
        // Do not cap large paths or bypass the composition's shared budget.
        for (const auto &frame : shape.animation().frames_) {
            obj->mRenderPointCost = std::max(obj->mRenderPointCost, frame.value_.start_.mPoints.size());
            obj->mRenderPointCost = std::max(obj->mRenderPointCost, frame.value_.end_.mPoints.size());
        }
    }

    return obj;
}'''),
'lottieitem.cpp': (
'''        if (data->mShape.isStatic()) {
            return std::max<size_t>(1, data->mShape.value().mPoints.size());
        }
        return size_t(kMaxPolyPoints);''',
'''        return data->mRenderPointCost;''')
}
out={}
for name,(before,after) in changes.items():
    p=root/name;s=p.read_text()
    if s.count(before)!=1:raise SystemExit('Unexpected pinned source: '+str(p))
    if name=='lottieitem.cpp':
        if 'kMaxShapeContentBudget = 15000;' not in s or 'contentBudget -= cost;' not in s:
            raise SystemExit('Shared safety budget changed')
        s=s.replace('// point count (worst case MAX_POLY_POINTS for animated polystars, since the\n// per-frame value isn\'t known yet); everything else is a cheap wrapper/paint', '// point count (worst case MAX_POLY_POINTS for animated polystars, since the\n// per-frame value isn\'t known yet); morph paths use the largest stored endpoint.\n// Everything else is a cheap wrapper/paint')
    out[p]=s.replace(before,after)
for p,s in out.items():p.write_text(s)
print('RLottie 53162 morph-path cost: PASS (shared 15000-unit budget retained)')
