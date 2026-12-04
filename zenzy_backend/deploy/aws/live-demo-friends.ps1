<#
.SYNOPSIS
  Makes the demo users (up to 50) (scripts/live-demo.ts) friends of every real account, so everyone sees them on the
  live map; -Remove takes those friendships away again.

.DESCRIPTION
  Writes straight to the production MongoDB from inside the API container (over SSM, like enable-ai.ps1).
  Demo accounts 21-50 that do not exist yet are created first (a copy of nguyen.minhanh with the same password,
  marked demo_live: true). Each new friendship is ACCEPTED and marked demo_live: true; a friendship that already
  exists is left as it is. -Remove deletes the demo_live friendships and the demo_live accounts (the first 20 seed
  accounts stay), together with their shops, deals and events. -ApproveShops approves the PENDING shops of those
  accounts (scripts/demo-content.ts creates them). Nobody gets a friend-request notification.
  Run `npm run live-demo -- stop` before -Remove so the apps receive location:hide.

    powershell -ExecutionPolicy Bypass -File zenzy_backend\deploy\aws\live-demo-friends.ps1
    powershell -ExecutionPolicy Bypass -File zenzy_backend\deploy\aws\live-demo-friends.ps1 -ApproveShops
    powershell -ExecutionPolicy Bypass -File zenzy_backend\deploy\aws\live-demo-friends.ps1 -Remove
#>
param(
  [switch]$Remove,
  [switch]$ApproveShops,
  [string]$Region = 'ap-southeast-1',
  [string]$StackName = 'zenzy'
)
$ErrorActionPreference = 'Stop'
# The demo names are Vietnamese: let the AWS CLI print UTF-8 (this file is saved with a BOM for Windows PowerShell).
$env:PYTHONUTF8 = '1'
$env:PYTHONIOENCODING = 'utf-8'

$instance = aws cloudformation describe-stacks --region $Region --stack-name $StackName `
  --query "Stacks[0].Outputs[?OutputKey=='InstanceId'].OutputValue" --output text
if ($LASTEXITCODE -ne 0 -or -not $instance -or $instance -eq 'None') { throw "Stack '$StackName' not found in $Region" }
$instance = $instance.Trim()

$js = @'
const { MongoClient } = require('mongodb');
const DEMO = ['nguyen.minhanh','tran.baongoc','le.hoangnam','pham.thuthao','vo.quocbao','dang.khanhlinh','bui.ducanh',
  'hoang.myduyen','do.tuankiet','ngo.thanhtam','duong.gialong','ly.ngocquynh','mai.xuanbach','trinh.phuongvy',
  'luong.hoaiphong','ta.kimchi','cao.minhkhoi','lam.thaonguyen','huynh.anphuc','vu.camtu',
  'phan.thanhhuong','truong.minhtri','dinh.baoan','ha.thuytien','quach.gianguyen','kieu.anhthu','lu.quanghuy',
  'la.ngocanh','tong.duckhang','vuong.hoailinh','chau.tuanvu','ung.myhanh','mac.thanhson','thai.kimngan',
  'to.hoanglong','giang.phuonganh','an.ductri','khuc.thaovy','bach.minhquan','doan.lanchi','ton.thatbao',
  'nghiem.haiyen','kim.ngocson','van.thuha','luu.giabao','tieu.mylinh','au.dangkhoa','phung.thanhthuy',
  'quan.vietanh','hua.bichngoc'];
const NAMES = { 'phan.thanhhuong': 'Phan Thanh Hương', 'truong.minhtri': 'Trương Minh Trí', 'dinh.baoan': 'Đinh Bảo An',
  'ha.thuytien': 'Hà Thủy Tiên', 'quach.gianguyen': 'Quách Gia Nguyên', 'kieu.anhthu': 'Kiều Anh Thư', 'lu.quanghuy': 'Lữ Quang Huy',
  'la.ngocanh': 'La Ngọc Ánh', 'tong.duckhang': 'Tống Đức Khang', 'vuong.hoailinh': 'Vương Hoài Linh', 'chau.tuanvu': 'Châu Tuấn Vũ',
  'ung.myhanh': 'Ưng Mỹ Hạnh', 'mac.thanhson': 'Mạc Thanh Sơn', 'thai.kimngan': 'Thái Kim Ngân', 'to.hoanglong': 'Tô Hoàng Long',
  'giang.phuonganh': 'Giang Phương Anh', 'an.ductri': 'An Đức Trí', 'khuc.thaovy': 'Khúc Thảo Vy', 'bach.minhquan': 'Bạch Minh Quân',
  'doan.lanchi': 'Đoàn Lan Chi', 'ton.thatbao': 'Tôn Thất Bảo', 'nghiem.haiyen': 'Nghiêm Hải Yến', 'kim.ngocson': 'Kim Ngọc Sơn',
  'van.thuha': 'Văn Thu Hà', 'luu.giabao': 'Lưu Gia Bảo', 'tieu.mylinh': 'Tiêu Mỹ Linh', 'au.dangkhoa': 'Âu Đăng Khoa',
  'phung.thanhthuy': 'Phùng Thanh Thủy', 'quan.vietanh': 'Quan Việt Anh', 'hua.bichngoc': 'Hứa Bích Ngọc' };
(async () => {
  const c = await new MongoClient(process.env.MONGODB_URI).connect();
  const d = c.db(process.env.MONGODB_DB || 'zenzy');
  const fr = d.collection('friendships');
  const users = d.collection('users');
  if (process.env.DEMO_MODE === 'remove') {
    const r = await fr.deleteMany({ demo_live: true });
    console.log('removed demo friendships:', r.deletedCount);
    // Accounts 21-50 were made by this script (demo_live: true); the first 20 come from the seed and stay.
    const ids = (await users.find({ demo_live: true }, { projection: { _id: 1 } }).toArray()).map((u) => u._id);
    if (ids.length) {
      await fr.deleteMany({ $or: [{ user_a: { $in: ids } }, { user_b: { $in: ids } }] });
      for (const [name, field] of [['credentials', 'user_id'], ['refresh_tokens', 'user_id'], ['device_tokens', 'user_id'], ['notifications', 'user_id']])
        await d.collection(name).deleteMany({ [field]: { $in: ids } });
      await d.collection('user_locations').deleteMany({ _id: { $in: ids } });
      // Their shops, deals and events (scripts/demo-content.ts), and anyone's participation in those events.
      const shopIds = (await d.collection('shops').find({ owner_id: { $in: ids } }, { projection: { _id: 1 } }).toArray()).map((x) => x._id);
      await d.collection('flash_deals').deleteMany({ shop_id: { $in: shopIds } });
      console.log('removed demo shops:', (await d.collection('shops').deleteMany({ _id: { $in: shopIds } })).deletedCount);
      const eventIds = (await d.collection('events').find({ host_id: { $in: ids } }, { projection: { _id: 1 } }).toArray()).map((x) => x._id);
      await d.collection('event_participants').deleteMany({ $or: [{ event_id: { $in: eventIds } }, { user_id: { $in: ids } }] });
      console.log('removed demo events:', (await d.collection('events').deleteMany({ _id: { $in: eventIds } })).deletedCount);
      console.log('removed demo accounts:', (await users.deleteMany({ _id: { $in: ids } })).deletedCount);
    }
  } else if (process.env.DEMO_MODE === 'approve') {
    // Shops the demo accounts 21-50 created with scripts/demo-content.ts: approve them like an admin would.
    const ids = (await users.find({ demo_live: true }, { projection: { _id: 1 } }).toArray()).map((u) => u._id);
    const now = new Date();
    const pending = await d.collection('shops').find({ owner_id: { $in: ids }, status: 'PENDING' }).toArray();
    for (const s of pending) {
      await d.collection('shops').updateOne({ _id: s._id }, { $set: { status: 'APPROVED', reject_reason: null, updated_at: now } });
      await d.collection('admin_audit_log').insertOne({ admin_id: null, action: 'SHOP_APPROVE', target_type: 'SHOP', target_id: s._id, reason: 'demo content', created_at: now });
      console.log('approved:', s.name);
    }
    console.log('approved demo shops:', pending.length);
  } else {
    // Accounts 21-50: a copy of the first seed account (same password hash), with their own name and e-mail.
    const template = await users.findOne({ username: DEMO[0] });
    const cred = await d.collection('credentials').findOne({ user_id: template._id });
    let made = 0;
    for (const [i, username] of DEMO.entries()) {
      if (i < 20 || (await users.findOne({ username }))) continue;
      const now = new Date();
      const { ObjectId } = require('mongodb');
      const _id = new ObjectId();
      const display = NAMES[username] || username;
      await users.insertOne({ ...template, _id, username, display_name: display, email: username.replace(/[^a-z0-9]/g, '') + '@zenzy-loadtest.vn',
        bio: 'Tài khoản demo bản đồ trực tiếp', avatar_url: null, warnings: 0, event_writes: 0, ghost_mode: false,
        location_sharing: { enabled: false, audience: 'FRIENDS', until: null, precise: true, hidden_from: [] },
        date_of_birth: new Date(Date.UTC(1995 + (i % 10), i % 12, 1 + (i % 27))), created_at: now, updated_at: now, demo_live: true });
      await d.collection('credentials').insertOne({ user_id: _id, password_hash: cred.password_hash });
      made++;
    }
    console.log('demo accounts created:', made);
    const demo = await d.collection('users').find({ username: { $in: DEMO } }, { projection: { username: 1 } }).toArray();
    const real = await d.collection('users').find({ username: { $nin: DEMO, $type: 'string' }, status: 'ACTIVE' }, { projection: { username: 1 } }).toArray();
    const now = new Date();
    const ops = [];
    for (const s of demo) for (const u of real) {
      const [a, b] = s._id.toHexString() < u._id.toHexString() ? [s._id, u._id] : [u._id, s._id];
      ops.push({ updateOne: { filter: { user_a: a, user_b: b }, update: { $setOnInsert: { status: 'ACCEPTED', requested_by: s._id, close_for: [], created_at: now, updated_at: now, demo_live: true } }, upsert: true } });
    }
    const r = ops.length ? await fr.bulkWrite(ops, { ordered: false }) : { upsertedCount: 0 };
    console.log('demo users:', demo.length, '| real accounts:', real.length, '(' + real.map((u) => u.username).join(', ') + ')');
    console.log('new friendships:', r.upsertedCount, '| already existed:', ops.length - r.upsertedCount);
  }
  console.log('demo_live friendships now:', await fr.countDocuments({ demo_live: true }));
  await c.close();
})().catch((e) => { console.error(e); process.exit(1); });
'@
$b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($js))
$mode = if ($Remove) { 'remove' } elseif ($ApproveShops) { 'approve' } else { 'add' }

$params = Join-Path ([IO.Path]::GetTempPath()) 'zenzy-live-demo-ssm.json'
$commands = @(
  'cd /opt/zenzy',
  "docker compose --env-file stack.env exec -T -e DEMO_MODE=$mode api node -e `"`$(echo $b64 | base64 -d)`""
)
[IO.File]::WriteAllText($params, (@{ commands = $commands } | ConvertTo-Json), (New-Object Text.UTF8Encoding $false))
$cmdId = aws ssm send-command --region $Region --instance-ids $instance --document-name AWS-RunShellScript `
  --comment "zenzy live demo friends $mode" --parameters "file://$params" --query 'Command.CommandId' --output text
Remove-Item $params
if ($LASTEXITCODE -ne 0) { throw 'send-command failed' }
do {
  Start-Sleep -Seconds 3
  $status = aws ssm get-command-invocation --region $Region --command-id $cmdId --instance-id $instance --query 'Status' --output text 2>$null
} while ($status -in @('Pending', 'InProgress', 'Delayed', ''))
aws ssm get-command-invocation --region $Region --command-id $cmdId --instance-id $instance `
  --query '[StandardOutputContent,StandardErrorContent]' --output text
if ($status -ne 'Success') { throw "finished with status $status" }
