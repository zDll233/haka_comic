import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haka_comic/config/app_config.dart';
import 'package:haka_comic/database/read_record_helper.dart';
import 'package:haka_comic/network/models.dart';
import 'package:haka_comic/utils/shared_preferences_util.dart';
import 'package:haka_comic/views/reader/providers/list_state_provider.dart';
import 'package:haka_comic/views/reader/providers/reader_provider.dart';
import 'package:haka_comic/views/reader/reader.dart';
import 'package:haka_comic/views/reader/state/comic_state.dart';
import 'package:haka_comic/views/reader/state/read_mode.dart';
import 'package:haka_comic/views/reader/widgets/reader_keyboard_listener.dart';
import 'package:haka_comic/views/reader/widgets/reader_settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final chapter = Chapter(
    uid: 'chapter-uid',
    title: 'Chapter 1',
    order: 1,
    updated_at: '',
    id: 'chapter-id',
  );

  setUp(() async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({});
    SharedPreferencesUtil.prefsWithCache =
        await SharedPreferencesWithCache.create(
          cacheOptions: const SharedPreferencesWithCacheOptions(),
        );
    AppConf().enableVolume = false;
    AppConf().readMode = ReadMode.vertical;
    AppConf().arrowScrollSpeed = 600.0;
    AppConf().wheelScrollSpeed = 1.0;
  });

  ReaderProvider createReaderProvider() {
    return ReaderProvider(
      state: ComicState(
        id: 'comic-id',
        title: 'Comic',
        chapters: [chapter],
        chapter: chapter,
        pageNo: 0,
      ),
      fetchImages: (_) => Completer<List<ImageBase>>().future,
      saveReadRecord: (ComicReadRecord record) async {},
    );
  }

  testWidgets(
    'continuous arrow scroll starts on KeyDown, ignores KeyRepeat, and stops on KeyUp',
    (tester) async {
      final deltas = <double>[];
      var fallbackCalled = 0;

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => ListStateProvider(),
          child: MaterialApp(
            home: Scaffold(
              body: ReaderKeyboardListener(
                continuousUpKeys: const {LogicalKeyboardKey.arrowUp},
                continuousDownKeys: const {LogicalKeyboardKey.arrowDown},
                onContinuousScroll: deltas.add,
                continuousScrollSpeedProvider: () => 500.0,
                handlers: {
                  LogicalKeyboardKey.arrowDown: () => fallbackCalled++,
                  LogicalKeyboardKey.arrowUp: () => fallbackCalled++,
                },
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));

      expect(fallbackCalled, 0);
      expect(deltas, isNotEmpty);
      expect(deltas.every((d) => d > 0), isTrue);
      // 20ms * 500 px/s = 10px per frame
      expect(deltas.last, closeTo(10.0, 0.5));

      final countBeforeRepeat = deltas.length;
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowDown);
      expect(fallbackCalled, 0);
      expect(deltas.length, countBeforeRepeat);

      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
      final countAfterUp = deltas.length;
      await tester.pump(const Duration(milliseconds: 40));
      expect(deltas.length, countAfterUp);
    },
  );

  testWidgets('continuous arrow scroll stops when focus is lost', (
    tester,
  ) async {
    final deltas = <double>[];

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ListStateProvider(),
        child: MaterialApp(
          home: Scaffold(
            body: ReaderKeyboardListener(
              continuousDownKeys: const {LogicalKeyboardKey.arrowDown},
              onContinuousScroll: deltas.add,
              continuousScrollSpeedProvider: () => 600.0,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 20));
    expect(deltas, isNotEmpty);

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    final countAfterUnfocus = deltas.length;
    await tester.pump(const Duration(milliseconds: 40));
    expect(deltas.length, countAfterUnfocus);
  });

  testWidgets('AppConf persists arrowScrollSpeed and wheelScrollSpeed', (
    tester,
  ) async {
    AppConf().arrowScrollSpeed = 1250.0;
    AppConf().wheelScrollSpeed = 2.4;

    expect(AppConf().arrowScrollSpeed, 1250.0);
    expect(AppConf().wheelScrollSpeed, 2.4);
    expect(
      SharedPreferencesUtil.prefsWithCache.getDouble('arrowScrollSpeed'),
      1250.0,
    );
    expect(
      SharedPreferencesUtil.prefsWithCache.getDouble('wheelScrollSpeed'),
      2.4,
    );
  });

  testWidgets('ReaderSettings renders separate arrow and wheel speed sliders', (
    tester,
  ) async {
    final readerProvider = createReaderProvider();
    final listStateProvider = ListStateProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ReaderProvider>.value(value: readerProvider),
          ChangeNotifierProvider<ListStateProvider>.value(
            value: listStateProvider,
          ),
        ],
        child: const MaterialApp(home: ReaderSettings()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('方向键滚动速度'), findsOneWidget);
    expect(find.text('滚轮滚动速度'), findsOneWidget);
    expect(find.text('600 px/s'), findsOneWidget);
    expect(find.text('1.0x'), findsOneWidget);
  });

  testWidgets(
    'VerticalList scales mouse wheel scroll delta by wheelScrollSpeed',
    (tester) async {
      AppConf().wheelScrollSpeed = 2.5;
      final readerProvider = createReaderProvider()
        ..handler.mutate([
          LocalImage(uid: 'p1', id: 'p1', url: 'p1.jpg'),
          LocalImage(uid: 'p2', id: 'p2', url: 'p2.jpg'),
          LocalImage(uid: 'p3', id: 'p3', url: 'p3.jpg'),
          LocalImage(uid: 'p4', id: 'p4', url: 'p4.jpg'),
        ]);
      final listStateProvider = ListStateProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ReaderProvider>.value(value: readerProvider),
            ChangeNotifierProvider<ListStateProvider>.value(
              value: listStateProvider,
            ),
          ],
          child: const MaterialApp(home: Reader()),
        ),
      );
      await tester.pump();

      final initialPixels =
          readerProvider.scrollOffsetController.position.pixels;
      final center = tester.getCenter(find.byType(Reader));
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      tester.binding.handlePointerEvent(pointer.hover(center));
      tester.binding.handlePointerEvent(pointer.scroll(const Offset(0, 100)));
      await tester.pump();

      final afterPixels = readerProvider.scrollOffsetController.position.pixels;
      expect(afterPixels - initialPixels, closeTo(250.0, 1.0));
    },
  );

  testWidgets(
    'VerticalList does not scroll on mouse wheel while Ctrl is held',
    (tester) async {
      AppConf().wheelScrollSpeed = 2.5;
      final readerProvider = createReaderProvider()
        ..handler.mutate([
          LocalImage(uid: 'p1', id: 'p1', url: 'p1.jpg'),
          LocalImage(uid: 'p2', id: 'p2', url: 'p2.jpg'),
          LocalImage(uid: 'p3', id: 'p3', url: 'p3.jpg'),
          LocalImage(uid: 'p4', id: 'p4', url: 'p4.jpg'),
        ]);
      final listStateProvider = ListStateProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ReaderProvider>.value(value: readerProvider),
            ChangeNotifierProvider<ListStateProvider>.value(
              value: listStateProvider,
            ),
          ],
          child: const MaterialApp(home: Reader()),
        ),
      );
      await tester.pump();

      final initialPixels =
          readerProvider.scrollOffsetController.position.pixels;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      final center = tester.getCenter(find.byType(Reader));
      final pointer = TestPointer(2, PointerDeviceKind.mouse);
      tester.binding.handlePointerEvent(pointer.hover(center));
      tester.binding.handlePointerEvent(pointer.scroll(const Offset(0, 100)));
      await tester.pump();

      expect(
        readerProvider.scrollOffsetController.position.pixels,
        closeTo(initialPixels, 0.01),
      );

      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
    },
  );
}
