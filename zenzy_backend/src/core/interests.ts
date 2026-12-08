import { foldVietnamese } from '../common/http';
import { EventType } from './types';

/**
 * The fixed list of interests a user can pick (sign-up step and profile), grouped like the app shows them.
 * Each interest has the words that mark a shop or an event as being about it. Words are matched on whole
 * words of the text with accents removed and lower-cased, so "Cà Phê Muối" and "ca phe" both mean coffee.
 * Avoid short words that are also common Vietnamese words without accents ("pho" is also "phố", "lau" is also
 * "lầu", "chay" is also "chạy", "nhac" is also "nhắc", "sach" is also "sạch", "sua chua" is also "sửa chữa", "kem tuoi" is also "kém tuổi").
 */
export const INTEREST_GROUPS = {
  SPORTS: {
    football: ['bong da', 'da banh', 'da bong', 'football', 'futsal', 'soccer'],
    badminton: ['cau long', 'badminton'],
    basketball: ['bong ro', 'basketball'],
    running: ['chay bo', 'running', 'marathon', 'jogging', 'chay 5k', 'chay 10k', 'chay 21k'],
    gym: ['gym', 'the hinh', 'fitness', 'yoga', 'calisthenics'],
    swimming: ['boi loi', 'ho boi', 'swimming'],
    volleyball: ['bong chuyen', 'volleyball'],
    tennis: ['tennis', 'pickleball', 'quan vot'],
    table_tennis: ['bong ban', 'ping pong'],
  },
  STUDY: {
    programming: ['lap trinh', 'coding', 'code', 'python', 'java', 'javascript', 'flutter', 'leetcode', 'thuat toan', 'hackathon', 'web'],
    english: ['tieng anh', 'english', 'ielts', 'toeic', 'toefl', 'speaking'],
    languages: ['tieng nhat', 'tieng han', 'tieng trung', 'tieng phap', 'tieng duc', 'japanese', 'korean', 'chinese', 'jlpt', 'topik', 'hsk'],
    exam_prep: ['on thi', 'luyen thi', 'cuoi ky', 'giua ky', 'exam', 'giai tich', 'dai so', 'xac suat', 'vat ly', 'hoa hoc', 'giai phau'],
    design: ['thiet ke', 'design', 'figma', 'photoshop', 'ui ux', 'illustrator'],
    business: ['kinh doanh', 'marketing', 'startup', 'khoi nghiep', 'tai chinh', 'business', 'dau tu'],
  },
  FOOD: {
    coffee: ['ca phe', 'cafe', 'coffee', 'latte', 'espresso', 'bac xiu', 'cold brew'],
    milk_tea: ['tra sua', 'milk tea', 'tra dao', 'tra chanh', 'bubble tea', 'tran chau'],
    street_food: ['an vat', 'banh trang', 'banh mi', 'com tam', 'bun bo', 'bun dau', 'banh canh', 'hu tieu', 'pha lau', 'xien que', 'street food', 'oc', 'pho bo', 'pho ga', 'banh xeo', 'com ga', 'goi cuon', 'bo bia'],
    restaurant: ['nha hang', 'restaurant', 'buffet', 'bbq', 'do nuong', 'lau thai', 'lau nuong', 'sushi', 'steak', 'dimsum'],
    bakery: ['banh ngot', 'bakery', 'tiem banh', 'croissant', 'banh kem', 'cake', 'banh flan', 'ice cream', 'gelato', 'tiem kem', 'kem dua', 'kem vani', 'che thap cam', 'che khuc bach'],
  },
  HOBBIES: {
    music: ['am nhac', 'music', 'acoustic', 'guitar', 'karaoke', 'concert', 'ban nhac', 'nghe nhac', 'nhac song'],
    games: ['game', 'board game', 'boardgame', 'esport', 'esports', 'co vua', 'chess', 'ma soi'],
    photography: ['chup anh', 'nhiep anh', 'photography', 'photo walk', 'film'],
    movies: ['xem phim', 'movie', 'cinema', 'rap phim'],
    reading: ['doc sach', 'book', 'book club', 'thu vien', 'library', 'sach cu', 'hoi sach', 'hieu sach'],
    shopping: ['mua sam', 'shopping', 'thrift', 'second hand', 'cho dem', 'hoi cho', 'handmade'],
    volunteering: ['tinh nguyen', 'volunteer', 'tu thien', 'nhat rac', 'phat com'],
    travel: ['du lich', 'travel', 'phuot', 'camping', 'trekking', 'da ngoai'],
  },
} as const;

export type InterestGroup = keyof typeof INTEREST_GROUPS;
export const INTEREST_IDS = Object.values(INTEREST_GROUPS).flatMap((g) => Object.keys(g)) as [string, ...string[]];
const GROUP_OF = new Map<string, InterestGroup>(
  (Object.entries(INTEREST_GROUPS) as Array<[InterestGroup, Record<string, readonly string[]>]>).flatMap(([group, items]) =>
    Object.keys(items).map((id) => [id, group] as [string, InterestGroup]),
  ),
);
const WORDS: Array<[string, string]> = Object.values(INTEREST_GROUPS).flatMap((g) =>
  Object.entries(g as Record<string, readonly string[]>).flatMap(([id, words]) => words.map((w) => [id, ` ${w} `] as [string, string])),
);

/** Lower-case words without accents, separated by single spaces and padded: " ca phe muoi ". */
function wordsOf(texts: Array<string | null | undefined>): string {
  const folded = foldVietnamese(texts.filter(Boolean).join(' ')).toLowerCase();
  return ` ${folded.replace(/[^a-z0-9]+/g, ' ').trim()} `;
}

/** The interests a shop or an event is about, from its text: ["coffee"] for "Cà Phê Muối Chú Long". */
export function interestTagsOf(...texts: Array<string | null | undefined>): string[] {
  const words = wordsOf(texts);
  const tags = new Set<string>();
  for (const [id, w] of WORDS) if (words.includes(w)) tags.add(id);
  return [...tags];
}

/** Events of these types count as matching anyone who picked an interest of the group. */
const GROUP_OF_EVENT_TYPE: Partial<Record<EventType, InterestGroup>> = { SPORTS: 'SPORTS', STUDY: 'STUDY' };

/** Does content with these tags (and, for an event, this type) match the user's interests? */
export function matchesInterests(interests: readonly string[], tags: readonly string[], eventType?: EventType): boolean {
  if (tags.some((t) => interests.includes(t))) return true;
  const group = eventType ? GROUP_OF_EVENT_TYPE[eventType] : undefined;
  return !!group && interests.some((i) => GROUP_OF.get(i) === group);
}
