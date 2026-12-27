from pathlib import Path
import sys
r=Path(sys.argv[1]);g=(r/'App/TGPickerGIF53141.m').read_text();p=(r/'App/TGStickerPanel.m').read_text()
assert 'TG42WorkerIndex(workerBacklog[0],workerBacklog[1])' in g and 'dispatch_async(Network(worker)' in g
assert 'TG42ResumeOffset(' in g and 'TG42ChunkOK(' in g and 'WriteAll(fd,reply.data)' in g
assert 'NSMutableData *out' not in g and 'O_NOFOLLOW' in g and 'rename(part.fileSystemRepresentation,path.fileSystemRepresentation)' in g
assert 'reservations[path]=@(expected)' in g and 'Unreserve(file)' in g and 'TG41_DISK_MAX' in g
assert 'AVAssetReaderTrackOutput' in g and 'CVPixelBufferLockBaseAddress' in g and 'SequentialFrames(asset,duration,count' in g
assert 'frames.count<2&&Wanted(key)' in g and 'copyCGImageAtTime' in g
assert 'FILE_REFERENCE_' in g and 'TG42GIFRetryReference(key)' in p and 'TG39Fetch(self.slot,@"savedGifs",nil' in p
assert 'gif_download_ms' in g and 'gif_decode_ms' in g
print('picker53142-source-test PASS (streamed resume, two bounded lanes, sequential decode, reference recovery, phase metrics; static only)')
