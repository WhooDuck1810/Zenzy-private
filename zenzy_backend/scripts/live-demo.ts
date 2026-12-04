/**
 * Live map demo: the 20 seeded demo users (scripts/loadtest.ts, scripts/seed-demo.ts) share their location and
 * move around Ho Chi Minh City at the same time, so a real phone can watch the map and judge whether it lags.
 * Unlike loadtest.ts this one is meant for the deployed server; it only signs in as the demo accounts.
 *
 *   npm run live-demo                         # 20 users, one update every ~8 s each, for 20 minutes
 *   npm run live-demo -- run 30 5             # 30 minutes, one update every ~5 s each
 *   npm run live-demo -- stop                 # the demo users stop sharing (friends get location:hide)
 *   LIVE_USERS=50 npm run live-demo           # 50 users (the first 20 come from the seed, 21-50 from `signup`)
 *
 * `signup` creates users 21-50 through the API. Production e-mails the sign-up code, so it runs against a temporary
 * local server with SMTP_HOST empty that points at the production database (as for the 20-user seed in NHAT_KY.md):
 *   LIVE_BASE_URL=http://localhost:3199 npm run live-demo -- signup
 *
 * Who sees them: their friends. To show them to every account, deploy/aws/live-demo-friends.ps1 makes each demo user
 * a friend of every real account (marked demo_live) and removes those friendships again with -Remove.
 *
 * It prints every 30 s: PUT /me/location response times, errors, and how long a friend's socket took to get
 * the location:update event (from the start of the PUT). The demo users' own sockets are connected too, like
 * open apps.
 */
import { io, Socket } from 'socket.io-client';

const BASE = (process.env.LIVE_BASE_URL ?? 'https://zenzy.dpdns.org').replace(/\/+$/, '');
const PASSWORD = process.env.LIVE_PASSWORD ?? 'Zenzy@2026';
const [mode = 'run', minutesArg = '20', intervalArg = '8'] = process.argv.slice(2);
const MINUTES = Number(minutesArg);
const INTERVAL_S = Number(intervalArg);

export const DEMO_USERNAMES = [
  'nguyen.minhanh', 'tran.baongoc', 'le.hoangnam', 'pham.thuthao', 'vo.quocbao', 'dang.khanhlinh', 'bui.ducanh',
  'hoang.myduyen', 'do.tuankiet', 'ngo.thanhtam', 'duong.gialong', 'ly.ngocquynh', 'mai.xuanbach', 'trinh.phuongvy',
  'luong.hoaiphong', 'ta.kimchi', 'cao.minhkhoi', 'lam.thaonguyen', 'huynh.anphuc', 'vu.camtu',
  // 21-50: added for the 50-user test (`signup` mode creates them).
  'phan.thanhhuong', 'truong.minhtri', 'dinh.baoan', 'ha.thuytien', 'quach.gianguyen', 'kieu.anhthu', 'lu.quanghuy',
  'la.ngocanh', 'tong.duckhang', 'vuong.hoailinh', 'chau.tuanvu', 'ung.myhanh', 'mac.thanhson', 'thai.kimngan',
  'to.hoanglong', 'giang.phuonganh', 'an.ductri', 'khuc.thaovy', 'bach.minhquan', 'doan.lanchi', 'ton.thatbao',
  'nghiem.haiyen', 'kim.ngocson', 'van.thuha', 'luu.giabao', 'tieu.mylinh', 'au.dangkhoa', 'phung.thanhthuy',
  'quan.vietanh', 'hua.bichngoc',
];
const DISPLAY: Record<string, string> = {
  'phan.thanhhuong': 'Phan Thanh Hương', 'truong.minhtri': 'Trương Minh Trí', 'dinh.baoan': 'Đinh Bảo An',
  'ha.thuytien': 'Hà Thủy Tiên', 'quach.gianguyen': 'Quách Gia Nguyên', 'kieu.anhthu': 'Kiều Anh Thư',
  'lu.quanghuy': 'Lữ Quang Huy', 'la.ngocanh': 'La Ngọc Ánh', 'tong.duckhang': 'Tống Đức Khang',
  'vuong.hoailinh': 'Vương Hoài Linh', 'chau.tuanvu': 'Châu Tuấn Vũ', 'ung.myhanh': 'Ưng Mỹ Hạnh',
  'mac.thanhson': 'Mạc Thanh Sơn', 'thai.kimngan': 'Thái Kim Ngân', 'to.hoanglong': 'Tô Hoàng Long',
  'giang.phuonganh': 'Giang Phương Anh', 'an.ductri': 'An Đức Trí', 'khuc.thaovy': 'Khúc Thảo Vy',
  'bach.minhquan': 'Bạch Minh Quân', 'doan.lanchi': 'Đoàn Lan Chi', 'ton.thatbao': 'Tôn Thất Bảo',
  'nghiem.haiyen': 'Nghiêm Hải Yến', 'kim.ngocson': 'Kim Ngọc Sơn', 'van.thuha': 'Văn Thu Hà',
  'luu.giabao': 'Lưu Gia Bảo', 'tieu.mylinh': 'Tiêu Mỹ Linh', 'au.dangkhoa': 'Âu Đăng Khoa',
  'phung.thanhthuy': 'Phùng Thanh Thủy', 'quan.vietanh': 'Quan Việt Anh', 'hua.bichngoc': 'Hứa Bích Ngọc',
};
const COUNT = Math.min(DEMO_USERNAMES.length, Number(process.env.LIVE_USERS ?? 20));

// Real places in HCMC; each user starts near one and wanders at walking or motorbike speed.
const SPOTS: [number, number][] = [
  [10.7745, 106.7033], [10.7704, 106.6905], [10.7762, 106.6993], [10.7789, 106.6911], [10.7924, 106.6934],
  [10.7586, 106.6836], [10.8035, 106.7352], [10.7733, 106.6869], [10.7821, 106.6914], [10.7549, 106.6772],
  [10.7987, 106.6836], [10.7828, 106.6812], [10.7871, 106.6905], [10.7618, 106.7048], [10.7916, 106.6985],
  [10.7608, 106.7035], [10.8016, 106.7089], [10.7993, 106.6779], [10.7292, 106.7197], [10.7747, 106.6929],
];

interface Sess { id: string; username: string; token: string; refresh: string; lat: number; lng: number; heading: number; speed: number; socket?: Socket }

async function http(token: string | null, method: string, path: string, body?: unknown) {
  const t0 = performance.now();
  const res = await fetch(`${BASE}${path}`, {
    method,
    headers: { 'content-type': 'application/json', ...(token ? { authorization: `Bearer ${token}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  return { status: res.status, ms: performance.now() - t0, json: text ? JSON.parse(text) : null };
}

async function login(username: string, i: number): Promise<Sess> {
  const r = await http(null, 'POST', '/v1/auth/login', { username, password: PASSWORD });
  if (r.status !== 200) throw new Error(`login ${username}: ${r.status} ${JSON.stringify(r.json)}`);
  const [lat, lng] = SPOTS[i % SPOTS.length];
  return {
    id: r.json.user.id, username, token: r.json.tokens.access_token, refresh: r.json.tokens.refresh_token,
    lat: lat + (Math.random() - 0.5) * 0.004, lng: lng + (Math.random() - 0.5) * 0.004,
    heading: Math.random() * 2 * Math.PI,
    speed: i % 3 === 0 ? 8 : 1.4, // m/s: every third user is on a motorbike, the rest walk
  };
}

async function signup() {
  for (const username of DEMO_USERNAMES.slice(20)) {
    const email = `${username.replace(/[^a-z0-9]/g, '')}@zenzy-loadtest.vn`;
    const i = DEMO_USERNAMES.indexOf(username);
    const a = await http(null, 'POST', '/v1/auth/register', { username, password: PASSWORD, date_of_birth: `${1995 + (i % 10)}-0${1 + (i % 9)}-1${i % 9}`, email });
    if (a.status === 409) { console.log(`${username}: exists`); continue; }
    if (!a.json?.dev_code) throw new Error(`${username}: no dev_code (${a.status} ${JSON.stringify(a.json)}); SMTP_HOST must be empty`);
    const b = await http(null, 'POST', '/v1/auth/register/verify', { email, code: a.json.dev_code });
    if (b.status !== 201) throw new Error(`${username}: verify ${b.status} ${JSON.stringify(b.json)}`);
    await http(b.json.tokens.access_token, 'PATCH', '/v1/me', { display_name: DISPLAY[username], bio: 'Tài khoản demo bản đồ trực tiếp' });
    console.log(`${username}: created`);
  }
}

async function refresh(s: Sess) {
  const r = await http(null, 'POST', '/v1/auth/refresh', { refresh_token: s.refresh });
  if (r.status !== 200) throw new Error(`refresh ${s.username}: ${r.status}`);
  s.token = r.json.access_token;
  s.refresh = r.json.refresh_token;
}

/** Moves the user `seconds` along its heading, turning a little, and keeps it inside the city. */
function step(s: Sess, seconds: number) {
  s.heading += (Math.random() - 0.5) * 0.8;
  const d = s.speed * seconds;
  s.lat += (d * Math.cos(s.heading)) / 111_320;
  s.lng += (d * Math.sin(s.heading)) / (111_320 * Math.cos((s.lat * Math.PI) / 180));
  if (s.lat < 10.72 || s.lat > 10.83 || s.lng < 106.64 || s.lng > 106.76) s.heading += Math.PI;
}

const pct = (xs: number[], p: number) => {
  if (!xs.length) return 0;
  const a = [...xs].sort((x, y) => x - y);
  return a[Math.min(a.length - 1, Math.floor((p / 100) * a.length))];
};
const fmt = (xs: number[]) => (xs.length ? `p50 ${pct(xs, 50).toFixed(0)} ms, p95 ${pct(xs, 95).toFixed(0)} ms, max ${Math.max(...xs).toFixed(0)} ms` : '-');

async function main() {
  console.log(`${mode} on ${BASE}`);
  if (mode === 'signup') return signup();
  const sessions = await Promise.all(DEMO_USERNAMES.slice(0, COUNT).map(login));
  console.log(`signed in ${sessions.length} demo users`);

  if (mode === 'stop') {
    await Promise.all(sessions.map((s) => http(s.token, 'PUT', '/v1/me/privacy', { sharing_enabled: false })));
    console.log('sharing off for all demo users');
    return;
  }

  for (const s of sessions) {
    const r = await http(s.token, 'PUT', '/v1/me/privacy', { sharing_enabled: true, ghost_mode: false, audience: 'FRIENDS', share_until: null });
    if (r.status !== 200) throw new Error(`privacy ${s.username}: ${r.status} ${JSON.stringify(r.json)}`);
  }

  // When each user's last PUT started, to time the socket delivery to its friends.
  const sentAt = new Map<string, number>();
  let putMs: number[] = [], deliveryMs: number[] = [];
  const allPut: number[] = [], allDelivery: number[] = [];
  const errors = new Map<string, number>();
  let puts = 0, events = 0;

  for (const s of sessions) {
    s.socket = io(BASE, { auth: { token: s.token }, transports: ['websocket'], reconnection: true });
    s.socket.on('location:update', (d: { user_id: string }) => {
      events++;
      const t = sentAt.get(d.user_id);
      if (t !== undefined) {
        deliveryMs.push(performance.now() - t);
        allDelivery.push(performance.now() - t);
      }
    });
    s.socket.on('connection:error', () => s.socket?.disconnect());
  }

  const stopAt = Date.now() + MINUTES * 60_000;
  let stopping = false;
  process.on('SIGINT', () => { stopping = true; });

  const loop = async (s: Sess, i: number) => {
    await new Promise((r) => setTimeout(r, (i / sessions.length) * INTERVAL_S * 1000)); // spread the users out
    while (!stopping && Date.now() < stopAt) {
      const wait = INTERVAL_S * (0.7 + Math.random() * 0.6);
      step(s, wait);
      sentAt.set(s.id, performance.now());
      try {
        let r = await http(s.token, 'PUT', '/v1/me/location', { latitude: s.lat, longitude: s.lng, accuracy: 8 + Math.random() * 12 });
        if (r.status === 401) {
          await refresh(s);
          s.socket!.auth = { token: s.token };
          s.socket!.disconnect().connect();
          r = await http(s.token, 'PUT', '/v1/me/location', { latitude: s.lat, longitude: s.lng, accuracy: 10 });
        }
        puts++;
        putMs.push(r.ms);
        allPut.push(r.ms);
        if (r.status !== 204) errors.set(String(r.status), (errors.get(String(r.status)) ?? 0) + 1);
      } catch {
        errors.set('network', (errors.get('network') ?? 0) + 1);
      }
      await new Promise((r) => setTimeout(r, wait * 1000));
    }
  };

  const started = Date.now();
  const report = setInterval(() => {
    const min = ((Date.now() - started) / 60_000).toFixed(1);
    const err = [...errors].map(([k, v]) => `${k}x${v}`).join(' ') || 'none';
    const live = sessions.filter((s) => s.socket?.connected).length;
    console.log(`[${min} min] PUT ${puts} (${fmt(putMs)}) | socket events ${events} (delivery ${fmt(deliveryMs)}) | sockets ${live}/${sessions.length} | errors ${err}`);
    putMs = [];
    deliveryMs = [];
  }, 30_000);

  // Access tokens last 15 minutes: renew every 12 so the sockets stay signed in.
  const renew = setInterval(() => {
    for (const s of sessions) {
      refresh(s).then(() => { s.socket!.auth = { token: s.token }; s.socket!.disconnect().connect(); }).catch(() => undefined);
    }
  }, 12 * 60_000);

  await Promise.all(sessions.map(loop));
  clearInterval(report);
  clearInterval(renew);
  for (const s of sessions) s.socket?.close();
  const err = [...errors].map(([k, v]) => `${k}x${v}`).join(' ') || 'none';
  console.log(`\nDONE ${((Date.now() - started) / 60_000).toFixed(1)} min: PUT ${allPut.length} (${fmt(allPut)}), socket events ${allDelivery.length} (delivery ${fmt(allDelivery)}), errors ${err}`);
  console.log('Positions stay on the map for up to 15 minutes; `npm run live-demo -- stop` hides them now.');
}

// Only when run directly: demo-content.ts imports DEMO_USERNAMES from here.
if (require.main === module) {
  main().catch((e) => {
    console.error(e);
    process.exit(1);
  });
}
