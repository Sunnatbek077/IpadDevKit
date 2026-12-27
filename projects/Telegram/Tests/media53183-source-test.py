from pathlib import Path
import sys
r=Path(sys.argv[1]);a=r/'App'
read=lambda n:(a/n).read_text()
disk=read('TG83MediaDisk.m');photo=read('TGPhotoService.m');avatar=read('TGChatAvatarService.m');anim=read('TGPickerGIF53141.m');storage=read('TGStorageController.m')
assert (r/'VERSION').read_text().strip() in ('0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
assert 'TG83MediaDisk.m' in (r/'install.sh').read_text()
assert 'TG83JPEGWrite(directory,path,data,TG83DiskPhoto)' in photo
assert 'TG83JPEGWrite(dir,path,data,TG83DiskAvatar)' in avatar
assert 'TG83CacheLimit(TG83DiskAnimation)' in anim and 'TG83CacheLimit(TG83DiskRaster)' in anim
assert 'reservations[path]=@(expected)' in anim and 'Unreserve(path)' in anim
assert 'TG83RawJoin(flight' in photo and photo.count('TG83RawFinish(flight')>=3
assert 'TG83StickerFlight(path,slot,photo,size)' in photo and 'TG83StickerFlight(path,slot,photo,s)' in photo
assert 'photo[@"access_hash"]' in photo and 'size[@"size"]' in photo
assert 'callbacks=[flights[identity] copy];[flights removeObjectForKey:identity];[priority removeObject:identity];}' in disk
assert 'TG83RawPrioritySnapshot()' in photo and 'TG83RawPromote(flight)' in photo
assert 'TG83DiskFits(total-old,data.length,cap)' in disk and 'NSDataWritingAtomic' in disk and 'timeIntervalSinceNow]>0' in disk
assert 'TG83Touch(path)' in photo and 'TG83Touch(path)' in avatar and 'TG83Touch(path)' in anim
assert 'TG83AnimationStorage(path,slot,i==6,YES)' in storage
assert 'if(!completedOnly&&[ext isEqual:@"part"])' in storage
assert 'p.row==4?@[@0,@1,@5,@6]' in storage and 'i==4)continue' in storage
assert 'TG83SetDiskMode(i)' in storage and 'TG83AnimationStorage(p,slot,i==6,NO)' in storage
print('media53183-source-test PASS (shared disk budget, source-flight wiring, protected cleanup)')
