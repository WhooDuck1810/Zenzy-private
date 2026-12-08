import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/core/state/load_state.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/features/report/data/report_repository.dart';
import 'package:zenzy_frontend/features/report/viewmodel/report_view_model.dart';
import 'package:zenzy_frontend/features/shops/data/shop_repository.dart';
import 'package:zenzy_frontend/features/shops/viewmodel/create_shop_view_model.dart';
import 'package:zenzy_frontend/features/shops/viewmodel/flash_deal_view_model.dart';
import 'package:zenzy_frontend/features/shops/viewmodel/my_shop_view_model.dart';
import 'package:zenzy_frontend/features/shops/viewmodel/shop_detail_view_model.dart';
import 'package:zenzy_frontend/features/shops/viewmodel/shop_reviews_view_model.dart';

import '../../map/fakes.dart' show FakeLocationService;

Shop aShop(String id, {String status = 'APPROVED', bool owner = false, String? reject, List<MenuItem> menu = const [], double lat = 10.8}) => Shop(
      id: id,
      name: 'Shop $id',
      address: '1 Street',
      latitude: lat,
      longitude: 106.7,
      hours: '8-22',
      description: 'Nice',
      coverUrl: 'http://x/cover.jpg',
      status: status,
      isOwner: owner,
      rejectReason: reject,
      menu: menu,
    );

Deal aDeal(String id, [String shop = 's1']) =>
    Deal(id: id, shopId: shop, title: 'Deal $id', discount: '-20%', startTime: 'a', endTime: 'b', status: 'ACTIVE', remainingSeconds: 600);

/// Repository giả: ghi lại các lần gọi và trả dữ liệu dựng sẵn, không chạm tới mạng.
class FakeShopRepository implements ShopRepository {
  Shop shop = aShop('s1');
  List<Shop> mineList = const [];
  final dealsByShop = <String, List<Deal>>{};
  Object? failWith;
  final failOn = <String, Object>{};
  final calls = <String>[];
  Map<String, dynamic>? lastFields;

  void _record(String name, [String detail = '']) {
    calls.add(detail.isEmpty ? name : '$name:$detail');
    final e = failOn[name] ?? failWith;
    if (e != null) throw e;
  }

  @override
  Future<Shop> detail(String id) async {
    _record('detail', id);
    return shop;
  }

  @override
  Future<List<Shop>> mine() async {
    _record('mine');
    return mineList;
  }

  @override
  Future<Shop> create(Map<String, dynamic> fields) async {
    lastFields = fields;
    _record('create');
    return aShop('new', status: 'PENDING');
  }

  @override
  Future<Shop> update(String id, Map<String, dynamic> fields) async {
    lastFields = fields;
    _record('update', id);
    return shop;
  }

  @override
  Future<List<Deal>> deals(String id, {String status = 'ACTIVE'}) async {
    _record('deals', id);
    return dealsByShop[id] ?? const [];
  }

  @override
  Future<Deal> createDeal(String id, String title, String discount, String? start, String end) async {
    _record('createDeal', '$id|$title|$discount|$start|$end');
    return aDeal('d9', id);
  }

  @override
  Future<Deal> endDeal(String id, String dealId) async {
    _record('endDeal', '$id|$dealId');
    dealsByShop[id] = [
      for (final d in dealsByShop[id] ?? const <Deal>[])
        if (d.id != dealId) d,
    ];
    return aDeal(dealId, id);
  }

  ReviewPage reviewPage = const ReviewPage(canReview: true);
  final reviewPagesByCursor = <String, ReviewPage>{};

  /// Trạng thái server gán cho đánh giá vừa lưu (PENDING khi bị giữ lại chờ admin).
  String savedStatus = 'VISIBLE';

  @override
  Future<ReviewPage> reviews(String id, {String? cursor}) async {
    _record('reviews', '$id|${cursor ?? ''}');
    return cursor == null ? reviewPage : reviewPagesByCursor[cursor]!;
  }

  @override
  Future<Review> saveReview(String id, int rating, String text) async {
    _record('saveReview', '$id|$rating|$text');
    final r = Review(id: 'r1', shopId: id, rating: rating, text: text, isMine: true, status: savedStatus);
    reviewPage = ReviewPage(average: rating.toDouble(), count: savedStatus == 'VISIBLE' ? 1 : 0, canReview: true, mine: r);
    return r;
  }

  @override
  Future<void> deleteReview(String id) async {
    _record('deleteReview', id);
    reviewPage = const ReviewPage(canReview: true);
  }
}

class FakeReportRepository implements ReportRepository {
  bool created = true;
  Object? failWith;
  final calls = <String>[];

  @override
  Future<ReportResult> report(String targetType, String targetId, String reason, String note) async {
    calls.add('$targetType|$targetId|$reason|$note');
    final e = failWith;
    if (e != null) throw e;
    return ReportResult(created);
  }
}

void main() {
  late FakeShopRepository repo;
  setUp(() => repo = FakeShopRepository());

  group('ShopDetailViewModel', () {
    late ShopDetailViewModel vm;
    tearDown(() => vm.dispose());

    test('loads the shop and measures the distance from the device', () async {
      repo.shop = aShop('s1', lat: 10.801);
      vm = ShopDetailViewModel(repo, FakeLocationService(), 's1');
      expect(vm.state, isA<Loading<Shop>>());
      await pumpEventQueue();
      final s = (vm.state as Ready<Shop>).value;
      expect(repo.calls, ['detail:s1']);
      expect(vm.distanceTo(s), closeTo(111, 2));
    });

    test('shows the error, then recovers on reload', () async {
      repo.failWith = OfflineException();
      vm = ShopDetailViewModel(repo, FakeLocationService(), 's1');
      await pumpEventQueue();
      expect(vm.state, isA<Failed<Shop>>());
      repo.failWith = null;
      await vm.reload();
      expect(vm.state, isA<Ready<Shop>>());
    });

    test('only the owner of an approved shop can create a deal or see the rejection', () {
      vm = ShopDetailViewModel(repo, FakeLocationService(), 's1');
      expect(ShopDetailViewModel.canCreateDeal(aShop('s', owner: true)), isTrue);
      expect(ShopDetailViewModel.canCreateDeal(aShop('s', owner: true, status: 'PENDING')), isFalse);
      expect(ShopDetailViewModel.canCreateDeal(aShop('s')), isFalse);
      expect(ShopDetailViewModel.showRejection(aShop('s', owner: true, status: 'REJECTED', reject: 'Blurry photo')), isTrue);
      expect(ShopDetailViewModel.showRejection(aShop('s', status: 'REJECTED', reject: 'Blurry photo')), isFalse);
      expect(ShopDetailViewModel.showRejection(aShop('s', owner: true)), isFalse);
    });
  });

  group('CreateShopViewModel', () {
    late CreateShopViewModel vm;
    tearDown(() => vm.dispose());

    CreateShopViewModel create({String? editingId}) => CreateShopViewModel(repo, editingId: editingId, latitude: 10.8, longitude: 106.7);

    test('needs a name, an address and complete menu items', () {
      vm = create();
      expect(vm.canSubmit, isFalse);
      vm.setName('C');
      vm.setAddress('1 Street');
      expect(vm.canSubmit, isFalse, reason: 'name too short');
      vm.setName('Cafe');
      expect(vm.canSubmit, isTrue);
      vm.addItem();
      expect(vm.canSubmit, isFalse, reason: 'empty menu item');
      vm.setItemName(0, 'Latte');
      vm.setItemPrice(0, 'abc');
      expect(vm.canSubmit, isFalse, reason: 'price is not a number');
      vm.setItemPrice(0, '45000');
      expect(vm.canSubmit, isTrue);
      vm.setAddress('1');
      expect(vm.canSubmit, isFalse);
    });

    test('submit does nothing while the form is invalid', () async {
      vm = create();
      expect(await vm.submit(), isNull);
      expect(repo.calls, isEmpty);
    });

    test('creates a shop that waits for approval', () async {
      vm = create()
        ..setName(' Cafe ')
        ..setDescription(' Cozy ')
        ..setAddress(' 1 Street ')
        ..setHours(' 8-22 ')
        ..setLocation(11.0, 107.0)
        ..addItem()
        ..setItemName(0, ' Latte ')
        ..setItemPrice(0, '45000');
      vm.finishCoverUpload('http://x/c.jpg');
      vm.finishItemPhotoUpload(0, 'http://x/latte.jpg');
      final s = await vm.submit();
      expect(s?.status, 'PENDING');
      expect(repo.calls, ['create']);
      expect(repo.lastFields, {
        'name': 'Cafe',
        'description': 'Cozy',
        'address': '1 Street',
        'hours': '8-22',
        'latitude': 11.0,
        'longitude': 107.0,
        'cover_url': 'http://x/c.jpg',
        'thumb_url': null,
        'topics': <String>[],
        'menu': [
          {'name': 'Latte', 'price': 45000.0, 'photo_url': 'http://x/latte.jpg'},
        ],
      });
      expect((vm.busy, vm.error), (false, null));
    });

    test('keeps the input and the error when the server refuses', () async {
      vm = create()
        ..setName('Cafe')
        ..setAddress('1 Street');
      repo.failWith = ApiException(422, 'BANNED_KEYWORD', 'Banned');
      expect(await vm.submit(), isNull);
      expect((vm.error as ApiException).code, 'BANNED_KEYWORD');
      expect(vm.name, 'Cafe');
    });

    test('editing fills the form from the shop and saves with update', () async {
      repo.shop = aShop('s1', menu: const [MenuItem('Latte', 45000, 'http://x/l.jpg'), MenuItem('Tea', 30000.4, null)]);
      vm = create(editingId: 's1');
      expect(vm.editing, isTrue);
      final before = vm.formVersion;
      await pumpEventQueue();
      expect((vm.name, vm.address, vm.hours, vm.description, vm.coverUrl), ('Shop s1', '1 Street', '8-22', 'Nice', 'http://x/cover.jpg'));
      expect(vm.menu.map((m) => (m.name, m.price, m.photoUrl)), [('Latte', '45000', 'http://x/l.jpg'), ('Tea', '30000', null)]);
      expect(vm.formVersion, before + 1, reason: 'the fields are rebuilt with the loaded values');
      expect(await vm.submit(), isNotNull);
      expect(repo.calls, ['detail:s1', 'update:s1']);
    });

    test('topics: at most three, loaded when editing, and the guess only shows when none is picked', () async {
      vm = create();
      expect(['coffee', 'bakery', 'music'].map(vm.toggleTopic), everyElement(isTrue));
      expect(vm.toggleTopic('reading'), isFalse);
      expect(vm.toggleTopic('bakery'), isTrue);
      expect(vm.payload['topics'], ['coffee', 'music']);
      vm.dispose();

      const base = Shop(id: 's1', name: 'Shop', latitude: 10.8, longitude: 106.7, tags: ['milk_tea'], topics: ['milk_tea']);
      repo.shop = base;
      vm = create(editingId: 's1');
      await pumpEventQueue();
      expect((vm.topics.single, vm.guessedTopics.isEmpty), ('milk_tea', true));
      vm.dispose();

      repo.shop = const Shop(id: 's1', name: 'Shop', latitude: 10.8, longitude: 106.7, tags: ['coffee']);
      vm = create(editingId: 's1');
      await pumpEventQueue();
      expect((vm.topics.isEmpty, vm.guessedTopics.single), (true, 'coffee'));
    });

    test('keeps an empty form when the shop cannot be loaded', () async {
      repo.failWith = OfflineException();
      vm = create(editingId: 's1');
      await pumpEventQueue();
      expect(vm.name, '');
    });

    test('removing an item rebuilds the fields', () {
      vm = create()
        ..addItem()
        ..addItem()
        ..setItemName(0, 'A')
        ..setItemName(1, 'B');
      final before = vm.formVersion;
      vm.removeItem(0);
      expect(vm.menu.single.name, 'B');
      expect(vm.formVersion, before + 1);
    });

    test('cover upload: busy while picking; a cancelled pick keeps the old cover', () {
      vm = create();
      vm.startCoverUpload();
      expect(vm.coverUploading, isTrue);
      vm.finishCoverUpload('http://x/1.jpg');
      expect((vm.coverUploading, vm.coverUrl), (false, 'http://x/1.jpg'));
      vm.startCoverUpload();
      vm.finishCoverUpload(null);
      expect(vm.coverUrl, 'http://x/1.jpg');
    });

    test('item photo upload: marks the item, and ignores an item removed meanwhile', () {
      vm = create()..addItem();
      vm.startItemPhotoUpload(0);
      expect(vm.photoUploadingFor, 0);
      vm.removeItem(0);
      vm.finishItemPhotoUpload(0, 'http://x/1.jpg');
      expect(vm.photoUploadingFor, -1);
      expect(vm.menu, isEmpty);
    });
  });

  group('MyShopViewModel', () {
    late MyShopViewModel vm;
    tearDown(() => vm.dispose());

    Future<void> open() async {
      vm = MyShopViewModel(repo);
      await pumpEventQueue();
    }

    test('loads my shops, and the deals of approved shops only', () async {
      repo
        ..mineList = [aShop('s1'), aShop('s2', status: 'PENDING'), aShop('s3', status: 'REJECTED', reject: 'No')]
        ..dealsByShop['s1'] = [aDeal('d1')];
      vm = MyShopViewModel(repo);
      expect(vm.state, isA<Loading<List<Shop>>>());
      expect(vm.shops, isEmpty);
      await pumpEventQueue();
      expect(vm.shops.map((s) => s.id), ['s1', 's2', 's3']);
      expect(repo.calls, ['mine', 'deals:s1']);
      expect(vm.dealsOf('s1').single.id, 'd1');
      expect(vm.dealsOf('s2'), isEmpty);
    });

    test('a shop still shows when its deals cannot be loaded', () async {
      repo
        ..mineList = [aShop('s1')]
        ..failOn['deals'] = OfflineException();
      await open();
      expect(vm.state, isA<Ready<List<Shop>>>());
      expect(vm.dealsOf('s1'), isEmpty);
    });

    test('shows the error, then recovers on reload', () async {
      repo.failWith = OfflineException();
      await open();
      expect(vm.state, isA<Failed<List<Shop>>>());
      repo.failWith = null;
      await vm.reload();
      expect(vm.state, isA<Ready<List<Shop>>>());
    });

    test('endDeal ends it and refreshes that shop\'s deals', () async {
      repo
        ..mineList = [aShop('s1')]
        ..dealsByShop['s1'] = [aDeal('d1'), aDeal('d2')];
      await open();
      expect(await vm.endDeal('s1', 'd1'), isTrue);
      expect(repo.calls, containsAllInOrder(['endDeal:s1|d1', 'deals:s1']));
      expect(vm.dealsOf('s1').map((d) => d.id), ['d2']);
    });

    test('endDeal keeps the deal and the error when the server refuses', () async {
      repo
        ..mineList = [aShop('s1')]
        ..dealsByShop['s1'] = [aDeal('d1')];
      await open();
      repo.failOn['endDeal'] = OfflineException();
      expect(await vm.endDeal('s1', 'd1'), isFalse);
      expect(vm.error, isA<OfflineException>());
      expect(vm.dealsOf('s1'), hasLength(1));
    });
  });

  group('FlashDealViewModel', () {
    final now = DateTime(2026, 11, 15, 9, 0);
    late FlashDealViewModel vm;
    setUp(() => vm = FlashDealViewModel(repo, 's1', now: () => now));
    tearDown(() => vm.dispose());

    test('needs a title of at least 2 characters and a discount', () async {
      expect(vm.canSubmit, isFalse);
      expect(await vm.submit(), isFalse);
      vm.setTitle('H');
      vm.setDiscount('-20%');
      expect(vm.canSubmit, isFalse);
      vm.setTitle('Happy hour');
      expect(vm.canSubmit, isTrue);
      vm.setDiscount('  ');
      expect(vm.canSubmit, isFalse);
      expect(repo.calls, isEmpty);
    });

    test('runs for 1 hour by default; the end time follows the choice', () {
      expect(vm.hours, 1);
      expect(vm.endsAt, DateTime(2026, 11, 15, 10, 0));
      vm.setHours(24);
      expect(vm.endsAt, DateTime(2026, 11, 16, 9, 0));
    });

    test('publishes a deal that starts now and ends in UTC', () async {
      vm
        ..setTitle(' Happy hour ')
        ..setDiscount(' -20% ')
        ..setHours(4);
      expect(await vm.submit(), isTrue);
      expect(repo.calls, ['createDeal:s1|Happy hour|-20%|null|${now.add(const Duration(hours: 4)).toUtc().toIso8601String()}']);
      expect((vm.busy, vm.error), (false, null));
    });

    test('keeps the error when the server refuses', () async {
      vm
        ..setTitle('Happy hour')
        ..setDiscount('-20%');
      repo.failWith = ApiException(409, 'DEAL_ACTIVE', 'Already running');
      expect(await vm.submit(), isFalse);
      expect((vm.error as ApiException).code, 'DEAL_ACTIVE');
    });
  });

  group('ShopReviewsViewModel', () {
    late FakeShopRepository repo;
    late ShopReviewsViewModel vm;
    setUp(() {
      repo = FakeShopRepository();
    });
    tearDown(() => vm.dispose());

    Future<void> open() async {
      vm = ShopReviewsViewModel(repo, 's1');
      await Future<void>.delayed(Duration.zero);
    }

    test('loads the summary and the reviews of the shop', () async {
      repo.reviewPage = const ReviewPage(average: 4.5, count: 2, canReview: true, items: [
        Review(id: 'a', shopId: 's1', rating: 5),
        Review(id: 'b', shopId: 's1', rating: 4),
      ]);
      await open();
      expect(repo.calls, ['reviews:s1|']);
      expect(vm.page!.average, 4.5);
      expect(vm.page!.items.map((r) => r.id), ['a', 'b']);
      expect(vm.mine, isNull);
    });

    test('needs 1 to 5 stars before saving; the comment is optional and trimmed', () async {
      await open();
      vm.startDraft();
      expect(vm.canSave, isFalse);
      expect(await vm.save(), ReviewSaveOutcome.failed);
      vm
        ..setDraftRating(4)
        ..setDraftText('  Good coffee ');
      expect(vm.canSave, isTrue);
      expect(await vm.save(), ReviewSaveOutcome.visible);
      expect(repo.calls, contains('saveReview:s1|4|Good coffee'));
      // The page is loaded again, so the average and "your review" are fresh.
      expect(repo.calls.last, 'reviews:s1|');
      expect(vm.mine!.rating, 4);
    });

    test('tapping a star starts the draft with that rating; editing starts from the old review', () async {
      await open();
      vm.startDraft(3);
      expect(vm.draftRating, 3);
      vm.setDraftText('ok');
      await vm.save();
      vm.startDraft();
      expect((vm.draftRating, vm.draftText), (3, 'ok'));
    });

    test('a held review is reported as waiting for a moderator', () async {
      repo.savedStatus = 'PENDING';
      await open();
      vm
        ..startDraft(2)
        ..setDraftText('hmm');
      expect(await vm.save(), ReviewSaveOutcome.waitingForReview);
      expect(vm.mine!.status, 'PENDING');
    });

    test('keeps the server error, e.g. CONTENT_REJECTED', () async {
      await open();
      repo.failOn['saveReview'] = ApiException(422, 'CONTENT_REJECTED', 'no');
      vm.startDraft(1);
      expect(await vm.save(), ReviewSaveOutcome.failed);
      expect((vm.error as ApiException).code, 'CONTENT_REJECTED');
      expect(vm.busy, isFalse);
    });

    test('deletes the own review', () async {
      await open();
      vm.startDraft(5);
      await vm.save();
      expect(await vm.delete(), isTrue);
      expect(vm.mine, isNull);
      expect(repo.calls, contains('deleteReview:s1'));
    });

    test('loads the next page and appends it', () async {
      repo.reviewPage = const ReviewPage(count: 2, items: [Review(id: 'a', shopId: 's1', rating: 5)], nextCursor: 'c2');
      repo.reviewPagesByCursor['c2'] = const ReviewPage(items: [Review(id: 'b', shopId: 's1', rating: 3)]);
      await open();
      await vm.loadMore();
      expect(vm.page!.items.map((r) => r.id), ['a', 'b']);
      expect(vm.page!.nextCursor, isNull);
      await vm.loadMore(); // nothing more to load
      expect(repo.calls.where((c) => c.startsWith('reviews')), hasLength(2));
    });
  });

  group('ReportViewModel (UC-16)', () {
    late FakeReportRepository reports;
    late ReportViewModel vm;
    setUp(() {
      reports = FakeReportRepository();
      vm = ReportViewModel(reports, targetType: 'POST', targetId: 'p1');
    });
    tearDown(() => vm.dispose());

    test('needs a reason', () async {
      expect(vm.canSubmit, isFalse);
      expect(await vm.submit(), ReportOutcome.failed);
      expect(reports.calls, isEmpty);
      var count = 0;
      vm.addListener(() => count++);
      vm.selectReason(reportReasons.first);
      expect((vm.canSubmit, count), (true, 1));
    });

    test('sends the target, the reason and the trimmed note', () async {
      vm
        ..selectReason('SPAM')
        ..setNote(' ads ');
      expect(await vm.submit(), ReportOutcome.sent);
      expect(reports.calls, ['POST|p1|SPAM|ads']);
      expect(vm.busy, isFalse);
    });

    test('a second report of the same item is acknowledged, not an error (SEQ-05)', () async {
      reports.created = false;
      vm.selectReason('SCAM');
      expect(await vm.submit(), ReportOutcome.alreadyReported);
      expect(vm.error, isNull);
    });

    test('keeps the error when sending fails', () async {
      reports.failWith = OfflineException();
      vm.selectReason('OTHER');
      expect(await vm.submit(), ReportOutcome.failed);
      expect(vm.error, isA<OfflineException>());
    });

    test('is busy while sending and ignores a second tap', () async {
      vm.selectReason('SPAM');
      final first = vm.submit();
      expect(vm.busy, isTrue);
      expect(await vm.submit(), ReportOutcome.failed);
      expect(await first, ReportOutcome.sent);
      expect(reports.calls, hasLength(1));
    });
  });
}
