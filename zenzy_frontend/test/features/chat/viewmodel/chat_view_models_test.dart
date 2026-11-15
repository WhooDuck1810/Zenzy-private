import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/core/state/load_state.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/data/realtime.dart';
import 'package:zenzy_frontend/features/chat/viewmodel/chat_room_view_model.dart';
import 'package:zenzy_frontend/features/chat/viewmodel/conversations_view_model.dart';
import 'package:zenzy_frontend/features/chat/viewmodel/new_chat_view_model.dart';

import '../fakes.dart';

FriendItem _friend(String id) =>
    FriendItem(requestId: 'r_$id', user: PublicUser(id: id, username: id, displayName: id.toUpperCase()), status: 'ACCEPTED');

void main() {
  late FakeChatRepository repo;
  late StreamController<RtEvent> realtime;

  setUp(() {
    repo = FakeChatRepository();
    realtime = StreamController<RtEvent>.broadcast(sync: true);
  });
  tearDown(() => realtime.close());

  group('ConversationsViewModel', () {
    late ConversationsViewModel vm;
    tearDown(() => vm.dispose());

    Future<void> open() async {
      vm = ConversationsViewModel(repo, realtime.stream);
      await pumpEventQueue();
    }

    test('loads every conversation first', () async {
      repo.conversationList = [aConversation('c1'), aConversation('c2')];
      vm = ConversationsViewModel(repo, realtime.stream);
      expect(vm.state, isA<Loading<Paged<Conversation>>>());
      expect(vm.conversations, isEmpty);
      await pumpEventQueue();
      expect(repo.calls, ['conversations:null']);
      expect(vm.conversations.map((c) => c.id), ['c1', 'c2']);
      expect(vm.offline, isFalse);
    });

    test('each tab asks for its own type; picking the same tab does nothing', () async {
      await open();
      var count = 0;
      vm.addListener(() => count++);
      vm.selectTab(ConversationsTab.all);
      expect(count, 0);
      vm.selectTab(ConversationsTab.groups);
      await pumpEventQueue();
      vm.selectTab(ConversationsTab.events);
      await pumpEventQueue();
      expect(repo.calls, ['conversations:null', 'conversations:GROUP', 'conversations:EVENT']);
      expect(vm.tab, ConversationsTab.events);
    });

    test('a new message reloads the list; other events do not', () async {
      await open();
      repo.calls.clear();
      realtime.add(const EventChanged('e1', null));
      await pumpEventQueue();
      expect(repo.calls, isEmpty);
      realtime.add(ChatMessage(aMessage('m1')));
      await pumpEventQueue();
      expect(repo.calls, ['conversations:null']);
    });

    test('marks cached data as offline; refresh keeps the list while loading', () async {
      repo
        ..conversationsOffline = true
        ..conversationList = [aConversation('c1')];
      await open();
      expect(vm.offline, isTrue);
      final refreshing = vm.refresh();
      expect(vm.conversations, hasLength(1));
      await refreshing;
    });

    test('shows the error, then recovers on reload', () async {
      repo.failWith = OfflineException();
      await open();
      expect(vm.state, isA<Failed<Paged<Conversation>>>());
      repo.failWith = null;
      await vm.reload();
      expect(vm.state, isA<Ready<Paged<Conversation>>>());
    });

    test('toggleMute flips the mute state and hide removes it, then both reload', () async {
      await open();
      repo.calls.clear();
      expect(await vm.toggleMute(aConversation('c1')), isTrue);
      expect(await vm.toggleMute(aConversation('c2', muted: true)), isTrue);
      expect(await vm.hide(aConversation('c1')), isTrue);
      await pumpEventQueue();
      expect(repo.calls.where((c) => !c.startsWith('conversations')), ['mute:c1|true', 'mute:c2|false', 'hide:c1']);
      expect(repo.calls.where((c) => c.startsWith('conversations')), isNotEmpty);
    });

    test('a failed action keeps the error', () async {
      await open();
      repo.failOn['hide'] = OfflineException();
      expect(await vm.hide(aConversation('c1')), isFalse);
      expect(vm.error, isA<OfflineException>());
    });
  });

  group('ChatRoomViewModel', () {
    late FakeUsers users;
    late FakeChatSession session;
    late Map<String, PublicUser> cache;
    late ChatRoomViewModel vm;

    setUp(() {
      users = FakeUsers();
      session = FakeChatSession();
      cache = {};
    });
    tearDown(() => vm.dispose());

    Future<void> open({bool group = false}) async {
      vm = ChatRoomViewModel(repo, users, session,
          realtime: realtime.stream, conversationId: 'c1', isGroup: group, myId: 'me1', senderCache: cache);
      await pumpEventQueue();
    }

    test('loads the latest messages newest first and marks the room read', () async {
      repo.latest = MessagePage([aMessage('old', at: '2026-11-15T09:00:00Z'), aMessage('new', at: '2026-11-15T10:00:00Z')], null);
      vm = ChatRoomViewModel(repo, users, session,
          realtime: realtime.stream, conversationId: 'c1', isGroup: false, myId: 'me1', senderCache: cache);
      expect(vm.loading, isTrue);
      expect(session.activeConversation, 'c1');
      await pumpEventQueue();
      expect(vm.loading, isFalse);
      expect(vm.shown.map((m) => m.id), ['new', 'old']);
      expect(repo.calls, ['messages:c1', 'markRead:c1']);
      expect(vm.showOffline, isFalse);
    });

    test('keeps the error when the first load fails', () async {
      repo.failWith = OfflineException();
      await open();
      expect(vm.loadError, isA<OfflineException>());
      expect(vm.shown, isEmpty);
      expect(vm.loading, isFalse);
    });

    test('marks cached messages as offline', () async {
      repo.messagesOffline = true;
      await open();
      expect(vm.showOffline, isTrue);
    });

    test('a message for this room appears at once and is marked read; others are ignored', () async {
      await open();
      repo.calls.clear();
      realtime.add(ChatMessage(aMessage('x', conversation: 'other')));
      expect(vm.shown, isEmpty);
      realtime.add(ChatMessage(aMessage('m1')));
      realtime.add(ChatMessage(aMessage('m1')));
      expect(vm.shown.map((m) => m.id), ['m1'], reason: 'the same message is not added twice');
      expect(repo.calls, ['markRead:c1', 'markRead:c1']);
    });

    test('loadOlder follows the cursor until there are no more pages', () async {
      repo.latest = MessagePage([aMessage('m3', at: '3')], 'm3');
      repo.older['m3'] = MessagePage([aMessage('m2', at: '2')], 'm2');
      repo.older['m2'] = MessagePage([aMessage('m1', at: '1')], null);
      await open();
      await vm.loadOlder();
      await vm.loadOlder();
      await vm.loadOlder();
      expect(vm.shown.map((m) => m.id), ['m3', 'm2', 'm1']);
      expect(repo.calls.where((c) => c.startsWith('messages')), ['messages:c1', 'messages:c1|m3', 'messages:c1|m2']);
    });

    test('loadOlder does not run twice at once and stops quietly on an error', () async {
      repo.latest = MessagePage([aMessage('m3')], 'm3');
      await open();
      final a = vm.loadOlder();
      final b = vm.loadOlder();
      await Future.wait([a, b]);
      expect(repo.calls.where((c) => c == 'messages:c1|m3'), hasLength(1));

      repo.latest = MessagePage([aMessage('m9')], 'm9');
      await vm.load();
      repo.failOn['messages'] = OfflineException();
      await vm.loadOlder();
      expect(vm.error, isNull);
    });

    test('the draft decides whether Send is enabled', () async {
      await open();
      expect(vm.canSend, isFalse);
      vm.setDraft('   ');
      expect(vm.canSend, isFalse);
      expect(await vm.send(), isFalse);
      vm.setDraft(' hi ');
      expect(vm.canSend, isTrue);
    });

    test('send clears the draft and shows the message as mine', () async {
      await open();
      vm.setDraft(' hi ');
      expect(await vm.send(), isTrue);
      expect(vm.draft, '');
      expect(repo.calls, contains('send:hi'));
      expect(vm.shown.single.content, 'hi');
      expect(vm.isMine(vm.shown.single), isTrue);
      expect(vm.isMine(aMessage('other')), isFalse);
    });

    test('a message written offline waits in the queue and still counts as sent (NFR-06)', () async {
      await open();
      repo.offline = true;
      vm.setDraft('later');
      expect(await vm.send(), isTrue);
      expect(vm.pending.single.content, 'later');
      expect(vm.isMine(vm.pending.single), isTrue);
      expect(vm.showOffline, isTrue);
      expect(vm.shown.single.pending, isTrue);
    });

    test('pending messages come first, newest first, and only for this room', () async {
      repo.latest = MessagePage([aMessage('m1')], null);
      repo.queued.value = [
        aMessage('q1', at: '2026-11-15T12:00:01Z', pending: true),
        aMessage('q2', at: '2026-11-15T12:00:02Z', pending: true),
        aMessage('qx', conversation: 'other', pending: true),
      ];
      await open();
      expect(vm.shown.map((m) => m.id), ['q2', 'q1', 'm1']);
    });

    test('when the queue for this room empties, the messages are reloaded', () async {
      repo.queued.value = [aMessage('q1', pending: true)];
      await open();
      repo.calls.clear();
      repo.latest = MessagePage([aMessage('m1')], null);
      repo.queued.value = const [];
      await pumpEventQueue();
      expect(repo.calls, ['messages:c1']);
      expect(vm.shown.map((m) => m.id), ['m1']);
    });

    test('a queue change for another room only redraws', () async {
      repo.queued.value = [aMessage('q1', pending: true), aMessage('qx', conversation: 'other', pending: true)];
      await open();
      repo.calls.clear();
      var count = 0;
      vm.addListener(() => count++);
      repo.queued.value = [aMessage('q1', pending: true)];
      await pumpEventQueue();
      expect(repo.calls, isEmpty);
      expect(count, 1);
    });

    test('a rejected message is put back in the box with the error', () async {
      await open();
      repo.failOn['send'] = ApiException(403, 'BLOCKED', 'Blocked');
      vm.setDraft('hi');
      expect(await vm.send(), isFalse);
      expect(vm.draft, 'hi');
      expect((vm.error as ApiException).code, 'BLOCKED');
    });

    test('mute and flush', () async {
      await open();
      expect(await vm.mute(), isTrue);
      await vm.flush();
      expect(repo.calls, containsAll(['mute:c1|true', 'flush']));
      repo.failOn['mute'] = OfflineException();
      expect(await vm.mute(), isFalse);
      expect(vm.error, isA<OfflineException>());
    });

    test('a group chat looks up each sender once, but never me', () async {
      users.names['u2'] = 'Lan';
      repo.latest = MessagePage([aMessage('m1', sender: 'u2'), aMessage('m2', sender: 'u2'), aMessage('m3', sender: 'me1')], null);
      await open(group: true);
      expect(users.asked, ['u2']);
      expect(vm.senderName('u2'), 'Lan');
      expect(vm.senderName('nobody'), '');
      realtime.add(ChatMessage(aMessage('m4', sender: 'u2')));
      await pumpEventQueue();
      expect(users.asked, ['u2']);
    });

    test('a failed sender lookup is retried next time; a direct chat never looks up names', () async {
      users.failWith = OfflineException();
      repo.latest = MessagePage([aMessage('m1', sender: 'u2')], null);
      await open(group: true);
      expect(cache, isEmpty);
      users.failWith = null;
      realtime.add(ChatMessage(aMessage('m2', sender: 'u2')));
      await pumpEventQueue();
      expect(users.asked, ['u2', 'u2']);
      vm.dispose();

      users.asked.clear();
      cache.clear();
      await open();
      expect(users.asked, isEmpty);
    });

    test('dispose clears the active conversation only if it is still this one', () async {
      await open();
      final other = ChatRoomViewModel(repo, users, session,
          realtime: realtime.stream, conversationId: 'c2', isGroup: false, myId: 'me1', senderCache: cache);
      expect(session.activeConversation, 'c2');
      await pumpEventQueue();
      vm.dispose();
      expect(session.activeConversation, 'c2');
      other.dispose();
      expect(session.activeConversation, isNull);
      await open();
    });
  });

  group('NewChatViewModel', () {
    late FakeFriends friends;
    late NewChatViewModel vm;
    setUp(() => friends = FakeFriends()..items = [_friend('a'), _friend('b')]);
    tearDown(() => vm.dispose());

    Future<void> open() async {
      vm = NewChatViewModel(repo, friends);
      await pumpEventQueue();
    }

    test('lists accepted friends', () async {
      vm = NewChatViewModel(repo, friends);
      expect(vm.state, isA<Loading<Paged<FriendItem>>>());
      expect(vm.friends, isEmpty);
      await pumpEventQueue();
      expect(vm.friends.map((f) => f.user.id), ['a', 'b']);
      expect(vm.group, isFalse);
    });

    test('shows the error, then recovers on reload', () async {
      friends.failWith = OfflineException();
      await open();
      expect(vm.state, isA<Failed<Paged<FriendItem>>>());
      friends.failWith = null;
      await vm.reload();
      expect(vm.friends, hasLength(2));
    });

    test('openDirect returns the conversation', () async {
      await open();
      final c = await vm.openDirect('a');
      expect(c?.id, 'direct_a');
      expect(repo.calls, ['openDirect:a']);
    });

    test('openDirect keeps the error when the server refuses', () async {
      await open();
      repo.failWith = ApiException(403, 'BLOCKED', 'Blocked');
      expect(await vm.openDirect('a'), isNull);
      expect((vm.error as ApiException).code, 'BLOCKED');
    });

    test('a group needs a name and at least one member', () async {
      await open();
      vm.setGroup(true);
      expect(vm.canCreateGroup, isFalse);
      expect(await vm.createGroup(), isNull);
      vm.toggle('a');
      expect((vm.isChosen('a'), vm.chosenCount, vm.canCreateGroup), (true, 1, false));
      vm.setGroupName('  ');
      expect(vm.canCreateGroup, isFalse);
      vm.setGroupName(' Team ');
      expect(vm.canCreateGroup, isTrue);
      vm.toggle('a');
      expect((vm.isChosen('a'), vm.canCreateGroup), (false, false));
      expect(repo.calls, isEmpty);
    });

    test('createGroup sends the trimmed name and the chosen members', () async {
      await open();
      var count = 0;
      vm.addListener(() => count++);
      vm
        ..setGroup(true)
        ..setGroupName(' Team ')
        ..toggle('a')
        ..toggle('b');
      expect(count, 4);
      final c = await vm.createGroup();
      expect(c?.name, 'Team');
      expect(repo.calls, ['createGroup:Team|a,b']);
    });

    test('createGroup keeps the error when it fails', () async {
      await open();
      vm
        ..setGroupName('Team')
        ..toggle('a');
      repo.failWith = OfflineException();
      expect(await vm.createGroup(), isNull);
      expect(vm.error, isA<OfflineException>());
    });
  });
}
