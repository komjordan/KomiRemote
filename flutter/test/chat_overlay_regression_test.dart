import 'package:dash_chat_2/dash_chat_2.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart' show SessionID;
import 'package:flutter_hbb/common/widgets/overlay.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/chat_model.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

class _Binding extends Fake implements RustdeskImpl {
  final sent = <String>[];

  @override
  String translate(
          {required String name, required String locale, dynamic hint}) =>
      name;

  @override
  Future<void> sessionSendChat(
      {required SessionID sessionId,
      required String text,
      dynamic hint}) async {}

  @override
  Future<void> cmSendChat(
      {required int connId, required String msg, dynamic hint}) async {
    sent.add(msg);
  }
}

class _Session extends Fake implements FFI {
  @override
  final SessionID sessionId = const Uuid().v4obj();
}

RawKeyDownEvent _enter({bool shift = false, bool repeat = false}) {
  return RawKeyDownEvent(
    data: RawKeyEventDataLinux(
      keyHelper: GtkKeyHelper(),
      isDown: true,
      modifiers: shift ? GtkKeyHelper.modifierShift : 0,
      specifiedLogicalKey: LogicalKeyboardKey.enter.keyId,
    ),
    repeat: repeat,
  );
}

// ChatModel reads the weak target at once. The list keeps each session
// reachable for its test, which a bare WeakReference does not.
final _retainedSessions = <_Session>[];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Binding binding;
  late ChatModel chat;

  setUp(() {
    binding = _Binding();
    platformFFI.setBindingForTesting(binding);
    final session = _Session();
    _retainedSessions.add(session);
    chat = ChatModel(WeakReference(session));
  });

  tearDown(() {
    chat.dispose();
    chat.inputNode.dispose();
  });

  test('an echoed message is cleared and a different draft is kept', () {
    expect(chatInputEchoesSent('bonjour\n', 'bonjour'), isTrue);
    expect(chatInputEchoesSent('bonjour ', 'bonjour'), isTrue);
    expect(chatInputEchoesSent('brouillon', 'bonjour'), isFalse);
    expect(chatInputEchoesSent('', 'bonjour'), isFalse);
  });

  testWidgets('Enter sends four messages and clears the field', (tester) async {
    const lines = [
      'Bonjour, je suis connecte',
      'Je vais verifier le dossier',
      'Est-ce que je peux envoyer le rapport ?',
      'Je vois les documents de maintenance',
    ];
    for (final line in lines) {
      chat.textController.text = line;
      final result = chat.inputNode.onKey!(chat.inputNode, _enter());
      expect(result, KeyEventResult.handled);
      expect(chat.textController.text, isEmpty);
      // Linux writes the submitted line back into the field.
      chat.textController.text = line;
      await tester.pump();
      expect(chat.textController.text, isEmpty, reason: line);
    }
    expect(binding.sent, lines);
    expect(chat.messages.values.single.chatMessages, hasLength(4));

    chat.textController.text = 'brouillon non envoye';
    await tester.pump(const Duration(milliseconds: 100));
    expect(chat.textController.text, 'brouillon non envoye');
    expect(binding.sent, lines);
  });

  testWidgets('Shift+Enter and an empty Enter do not send', (tester) async {
    chat.textController.text = 'ligne';
    expect(
      chat.inputNode.onKey!(chat.inputNode, _enter(shift: true)),
      KeyEventResult.ignored,
    );
    expect(binding.sent, isEmpty);
    expect(chat.textController.text, 'ligne');

    chat.textController.text = '   ';
    expect(
      chat.inputNode.onKey!(chat.inputNode, _enter()),
      KeyEventResult.handled,
    );
    expect(binding.sent, isEmpty);

    chat.textController.text = 'ligne';
    expect(
      chat.inputNode.onKey!(chat.inputNode, _enter(repeat: true)),
      KeyEventResult.handled,
    );
    expect(binding.sent, isEmpty);
    expect(chat.textController.text, 'ligne');
  });

  testWidgets('sending does not clear a different draft', (tester) async {
    chat.textController.text = 'brouillon';
    chat.send(ChatMessage(
      text: 'deja parti',
      user: chat.me,
      createdAt: DateTime.now(),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(chat.textController.text, 'brouillon');
    expect(binding.sent, ['deja parti']);
  });

  testWidgets('the chat follows new messages unless the reader moved up',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ListView.builder(
        reverse: true,
        controller: chat.scrollController,
        itemCount: 40,
        itemBuilder: (_, index) => SizedBox(height: 30, child: Text('$index')),
      ),
    ));
    chat.scrollController.jumpTo(180);
    await tester.pump();

    chat.scrollChatToLatest();
    await tester.pump();
    expect(chat.scrollController.offset, 180);

    chat.scrollChatToLatest(force: true);
    await tester.pump();
    expect(chat.scrollController.offset, 0);
  });

  test('desktop chat overlay is about 380 x 520 and shrinks on a small window',
      () {
    expect(
      chatOverlaySize(const Size(1600, 900), desktop: true),
      const Size(380, 520),
    );
    expect(
      chatOverlaySize(const Size(400, 360), desktop: true),
      const Size(376, 316),
    );
    expect(
      chatOverlaySize(const Size(400, 800), desktop: false),
      const Size(250, 350),
    );
  });
}
