import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:haka_comic/config/app_config.dart';
import 'package:haka_comic/views/reader/providers/list_state_provider.dart';

typedef KeyHandler = VoidCallback?;

class ReaderKeyboardListener extends StatefulWidget {
  final Widget child;
  final Map<LogicalKeyboardKey, KeyHandler> handlers;
  final Set<LogicalKeyboardKey> continuousUpKeys;
  final Set<LogicalKeyboardKey> continuousDownKeys;
  final void Function(double delta)? onContinuousScroll;
  final double Function()? continuousScrollSpeedProvider;

  const ReaderKeyboardListener({
    super.key,
    required this.child,
    this.handlers = const {},
    this.continuousUpKeys = const {},
    this.continuousDownKeys = const {},
    this.onContinuousScroll,
    this.continuousScrollSpeedProvider,
  });

  static final Set<LogicalKeyboardKey> _ctrlKeys = {
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.controlRight,
    LogicalKeyboardKey.control,
  };

  @override
  State<ReaderKeyboardListener> createState() => _ReaderKeyboardListenerState();
}

class _ReaderKeyboardListenerState extends State<ReaderKeyboardListener>
    with SingleTickerProviderStateMixin {
  late final FocusNode _focusNode;
  final Set<LogicalKeyboardKey> _heldUpKeys = {};
  final Set<LogicalKeyboardKey> _heldDownKeys = {};
  Ticker? _scrollTicker;
  Duration? _lastTickElapsed;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  void didUpdateWidget(covariant ReaderKeyboardListener oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onContinuousScroll == null) {
      _stopContinuousScroll();
      return;
    }
    _heldUpKeys.removeWhere((k) => !widget.continuousUpKeys.contains(k));
    _heldDownKeys.removeWhere((k) => !widget.continuousDownKeys.contains(k));
    _syncScrollTicker();
  }

  void _syncScrollTicker() {
    final shouldScroll =
        widget.onContinuousScroll != null &&
        (_heldUpKeys.isNotEmpty || _heldDownKeys.isNotEmpty);
    if (!shouldScroll) {
      _scrollTicker?.stop();
      _lastTickElapsed = null;
      return;
    }
    _scrollTicker ??= createTicker(_onTick);
    if (!_scrollTicker!.isActive) {
      _lastTickElapsed = Duration.zero;
      _scrollTicker!.start();
    }
  }

  void _stopContinuousScroll() {
    _heldUpKeys.clear();
    _heldDownKeys.clear();
    _scrollTicker?.stop();
    _lastTickElapsed = null;
  }

  void _onTick(Duration elapsed) {
    final prev = _lastTickElapsed;
    _lastTickElapsed = elapsed;
    if (prev == null) return;

    final direction =
        (_heldDownKeys.isNotEmpty ? 1 : 0) - (_heldUpKeys.isNotEmpty ? 1 : 0);
    if (direction == 0) return;

    final dtSeconds =
        ((elapsed - prev).inMicroseconds / Duration.microsecondsPerSecond)
            .clamp(0.0, 0.05);
    if (dtSeconds <= 0.0) return;

    final speed =
        widget.continuousScrollSpeedProvider?.call() ??
        AppConf().arrowScrollSpeed;
    widget.onContinuousScroll?.call(direction * speed * dtSeconds);
  }

  @override
  void dispose() {
    _scrollTicker?.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      includeSemantics: false,
      onFocusChange: (hasFocus) {
        if (!hasFocus) {
          _stopContinuousScroll();
        }
      },
      onKeyEvent: (FocusNode node, KeyEvent event) {
        if (ReaderKeyboardListener._ctrlKeys.contains(event.logicalKey)) {
          if (event is KeyUpEvent) {
            context.stateReader.isCtrlPressed = false;
            context.stateReader.physics = const BouncingScrollPhysics();
          } else if (event is KeyDownEvent) {
            context.stateReader.isCtrlPressed = true;
            context.stateReader.physics = const NeverScrollableScrollPhysics();
          }
          return KeyEventResult.handled;
        }
        if (widget.onContinuousScroll != null) {
          final isUpKey = widget.continuousUpKeys.contains(event.logicalKey);
          final isDownKey = widget.continuousDownKeys.contains(
            event.logicalKey,
          );
          if (isUpKey || isDownKey) {
            if (event is KeyDownEvent) {
              if (isUpKey) _heldUpKeys.add(event.logicalKey);
              if (isDownKey) _heldDownKeys.add(event.logicalKey);
              _syncScrollTicker();
            } else if (event is KeyUpEvent) {
              _heldUpKeys.remove(event.logicalKey);
              _heldDownKeys.remove(event.logicalKey);
              _syncScrollTicker();
            }
            // KeyRepeatEvent 直接拦截，避免触发系统重复延迟后的跳步
            return KeyEventResult.handled;
          }
        }
        if (event is KeyDownEvent || event is KeyRepeatEvent) {
          final handler = widget.handlers[event.logicalKey];
          handler?.call();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: widget.child,
    );
  }
}
