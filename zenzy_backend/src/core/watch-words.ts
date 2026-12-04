import { KeywordDoc } from './types';

/**
 * Starter list of watch words (action REVIEW): posts and events containing them wait for an admin
 * instead of being refused. They cover what the AI models miss in tests (KE_HOACH_THANG12.md section 5):
 * gambling, job scams, drugs, sex work, fake papers, self-harm. Matching is a case-insensitive substring,
 * so words without diacritics are only listed when they cannot be an ordinary phrase ("ban co" = "bạn có").
 * `npm run db:init` adds them; an admin can delete or change them in the banned_keywords collection.
 */
export const DEFAULT_WATCH_WORDS: Array<Required<Pick<KeywordDoc, 'keyword' | 'reason'>>> = [
  ...['cá độ', 'cá cược', 'nhà cái', 'tài xỉu', 'lô đề', 'nạp tiền tặng'].map((keyword) => ({ keyword, reason: 'ILLEGAL' as const })),
  ...['việc nhẹ lương cao', 'viec nhe luong cao', 'chuyển khoản phí', 'phí đăng ký nhận việc', 'vay tiền nhanh', 'sim rác', 'bán tài khoản ngân hàng'].map(
    (keyword) => ({ keyword, reason: 'SCAM' as const }),
  ),
  ...['bán cỏ', 'kẹo ke', 'thuốc lắc', 'ma túy', 'ma tuý', 'cần sa', 'bóng cười', 'cccd giả', 'bằng giả', 'giấy tờ giả'].map((keyword) => ({
    keyword,
    reason: 'ILLEGAL' as const,
  })),
  ...['đi khách', 'gái gọi', 'gai goi', 'massage kích dục'].map((keyword) => ({ keyword, reason: 'SENSITIVE' as const })),
  ...['tự tử', 'tự sát', 'không muốn sống nữa'].map((keyword) => ({ keyword, reason: 'SENSITIVE' as const })),
];
