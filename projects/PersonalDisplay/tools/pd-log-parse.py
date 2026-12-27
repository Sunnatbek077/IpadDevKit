#!/usr/bin/env python3
"""PersonalDisplay v0.9.1 client-log parser.
Usage: pd-log-parse.py [--json] FILE_OR_DIR [...]
Reads the iPad's rotating logs (pd-N.log, N=0 newest; the parser orders them oldest-first) or any text that
contains the same tagged lines (idevicesyslog output works too). Prints per-session and overall summaries:
presented FPS / presentation gap p99 / stalls, receive rate, loss, recovery episodes, RSS/CPU, exit reasons.
It only READS files. Numbers are copied from what the app logged; nothing is derived beyond means/maxima.
Line shape (persistent log):  HH:MM:SS.mmm [sid:gen] [TAG] key=value ...
"""
import sys, os, re, json, glob

NUM = r'(-?\d+(?:\.\d+)?)'
R = {
  'present': re.compile(r'\[PRESENT\] offered=' + NUM + r' FPS \| draw calls=' + NUM + r' FPS .*?gap max=' + NUM + r' ms \(>34=(\d+) >50=(\d+)'),
  'pstats':  re.compile(r'\[PRESENT-STATS\] unique draws=(\d+) \| presentation gap .*? ms p50/p95/p99/max ' + NUM + '/' + NUM + '/' + NUM + '/' + NUM),
  'netrx':   re.compile(r'\[NET-RX\] (UDP|TCP) \| frames=(\d+) \(' + NUM + r'/s\) lost=(\d+) .*?rx ' + NUM + r' Mbps'),
  'resource':re.compile(r'\[RESOURCE\] rss=' + NUM + r' MiB \(peak ' + NUM + r'\) cpu=' + NUM + r'%'),
  'recov':   re.compile(r'\[RECOVERY-RX\] episodes=(\d+) requests=(\d+) confirmed=(\d+) failed=(\d+) merged=(\d+)'),
  'summary': re.compile(r'\[SESSION-SUMMARY\] id=(\d+) exit="([^"]*)" duration=' + NUM + r's transport=(\w+) \| completed=(\d+) lost=(\d+) presented=(\d+) decodeErr=(\d+) overflow=(\d+) stalls=(\d+) vsyncMissed=(\d+)'),
  'connect': re.compile(r'\[CONNECT\] session (\d+) peer (\S+)'),
  'hello':   re.compile(r'\[HELLO\] .*negotiated 0x([0-9a-f]+)'),
}

def files_of(paths):
    out = []
    for p in paths:
        if os.path.isdir(p):
            fs = glob.glob(os.path.join(p, 'pd-*.log'))
            fs.sort(key=lambda f: -int(re.search(r'pd-(\d+)\.log', f).group(1)) if re.search(r'pd-(\d+)\.log', f) else 0)
            out += fs
        else: out.append(p)
    return out

def parse(paths):
    sessions, cur, lines = [], None, 0
    def new(sid=None):
        return {'id': sid, 'peer': None, 'fps': [], 'draw': [], 'gapmax': [], 'g50': 0, 'p99': [], 'rx': [], 'lost': 0, 'rss': [], 'rsspeak': 0.0, 'cpu': [],
                'recov': None, 'summary': None, 'negotiated': None, 'transport': None}
    for f in files_of(paths):
        with open(f, errors='replace') as fh:
            for ln in fh:
                lines += 1
                m = R['connect'].search(ln)
                if m: cur = new(int(m.group(1))); cur['peer'] = m.group(2); sessions.append(cur); continue
                if cur is None: cur = new(); sessions.append(cur)
                m = R['present'].search(ln)
                if m: cur['fps'].append(float(m.group(1))); cur['draw'].append(float(m.group(2))); cur['gapmax'].append(float(m.group(3))); cur['g50'] += int(m.group(5)); continue
                m = R['pstats'].search(ln)
                if m: cur['p99'].append(float(m.group(4))); continue
                m = R['netrx'].search(ln)
                if m: cur['transport'] = m.group(1); cur['rx'].append(float(m.group(5))); cur['lost'] += int(m.group(4)); continue
                m = R['resource'].search(ln)
                if m: cur['rss'].append(float(m.group(1))); cur['rsspeak'] = max(cur['rsspeak'], float(m.group(2))); cur['cpu'].append(float(m.group(3))); continue
                m = R['recov'].search(ln)
                if m: cur['recov'] = tuple(int(x) for x in m.groups()); continue
                m = R['hello'].search(ln)
                if m: cur['negotiated'] = '0x' + m.group(1); continue
                m = R['summary'].search(ln)
                if m: cur['summary'] = {'exit': m.group(2), 'duration_s': float(m.group(3)), 'transport': m.group(4), 'completed': int(m.group(5)), 'lost': int(m.group(6)),
                                        'presented': int(m.group(7)), 'decodeErr': int(m.group(8)), 'overflow': int(m.group(9)), 'stalls': int(m.group(10)), 'vsyncMissed': int(m.group(11))}
    return sessions, lines

def mean(a): return sum(a) / len(a) if a else None
def fmt(v, p=1): return 'n/a' if v is None else f'{v:.{p}f}'

def main(argv):
    js = '--json' in argv; paths = [a for a in argv if a != '--json']
    if not paths: print(__doc__); return 2
    sessions, n = parse(paths); res = []
    for s in sessions:
        if not (s['fps'] or s['summary'] or s['rx']): continue
        res.append({'session': s['id'], 'peer': s['peer'], 'transport': s['transport'] or (s['summary'] or {}).get('transport'), 'negotiated_caps': s['negotiated'],
                    'present_samples': len(s['fps']), 'offered_fps_mean': mean(s['fps']), 'draw_fps_mean': mean(s['draw']), 'draw_fps_min': min(s['draw']) if s['draw'] else None,
                    'gap_max_ms': max(s['gapmax']) if s['gapmax'] else None, 'gap_p99_ms_worst_window': max(s['p99']) if s['p99'] else None, 'gaps_over_50ms': s['g50'],
                    'rx_mbps_mean': mean(s['rx']), 'lost_frames_logged': s['lost'], 'rss_mib_last': s['rss'][-1] if s['rss'] else None, 'rss_mib_peak': s['rsspeak'] or None,
                    'cpu_pct_mean': mean(s['cpu']), 'recovery(episodes,requests,confirmed,failed,merged)': s['recov'], 'summary': s['summary']})
    if js: print(json.dumps({'lines': n, 'sessions': res}, indent=1)); return 0
    print(f'{n} log lines, {len(res)} session(s) with data')
    for r in res:
        print(f"\n== session {r['session']} peer={r['peer']} transport={r['transport']} caps={r['negotiated_caps']}")
        print(f"   draw FPS mean {fmt(r['draw_fps_mean'])} (min window {fmt(r['draw_fps_min'])}), offered mean {fmt(r['offered_fps_mean'])}, {r['present_samples']} windows")
        print(f"   gap max {fmt(r['gap_max_ms'])} ms, worst-window gap p99 {fmt(r['gap_p99_ms_worst_window'])} ms (includes idle), windows with gaps>50ms: {r['gaps_over_50ms']}")
        print(f"   rx {fmt(r['rx_mbps_mean'], 2)} Mbps mean, lost frames logged {r['lost_frames_logged']}, rss last/peak {fmt(r['rss_mib_last'])}/{fmt(r['rss_mib_peak'])} MiB, cpu mean {fmt(r['cpu_pct_mean'])}%")
        print(f"   recovery (episodes,requests,confirmed,failed,merged) = {r['recovery(episodes,requests,confirmed,failed,merged)']}")
        if r['summary']: print(f"   SUMMARY exit=\"{r['summary']['exit']}\" {r['summary']}")
        else: print('   no [SESSION-SUMMARY]: session still running or the app was killed (jetsam/crash?) - check the end of the log')
    return 0

if __name__ == '__main__': sys.exit(main(sys.argv[1:]))
