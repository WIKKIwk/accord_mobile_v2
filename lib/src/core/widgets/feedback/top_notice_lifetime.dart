part of 'top_notice.dart';

_TopNoticeHandle? _currentTopNotice;

class _TopNoticeHandle {
  _TopNoticeHandle(this._close, {VoidCallback? onTimeout})
      : _onTimeout = onTimeout;

  final VoidCallback _close;
  final VoidCallback? _onTimeout;
  Timer? _timer;
  bool _closed = false;

  void close() {
    if (_closed) {
      return;
    }
    abandon();
    _close();
  }

  void abandon() {
    _closed = true;
    _timer?.cancel();
    _timer = null;
    if (identical(_currentTopNotice, this)) {
      _currentTopNotice = null;
    }
  }

  void autoCloseAfter(Duration duration) {
    _timer?.cancel();
    _timer = Timer(duration, () {
      if (_currentTopNotice == this) {
        final onTimeout = _onTimeout;
        if (onTimeout != null) {
          onTimeout();
        } else {
          _currentTopNotice = null;
          close();
        }
      }
    });
  }
}

/// A route may unmount its copy of a notice while the same messenger still
/// displays it on the next page. Only the owner's removal ends its lifetime.
class _NoticeContent extends StatefulWidget {
  const _NoticeContent({
    required this.owner,
    required this.handle,
    required this.child,
  });

  final BuildContext owner;
  final _TopNoticeHandle handle;
  final Widget child;

  @override
  State<_NoticeContent> createState() => _NoticeContentState();
}

class _NoticeContentState extends State<_NoticeContent> {
  @override
  Widget build(BuildContext context) => widget.child;

  @override
  void dispose() {
    final owner = widget.owner;
    final handle = widget.handle;
    // Children are disposed before their parent in the same frame.
    scheduleMicrotask(() {
      if (!owner.mounted) handle.close();
    });
    super.dispose();
  }
}
