import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:web/web.dart' as web;

NavigatorObserver? browserHistory() => _BrowserHistory();

/// Gives every page the app opens an entry of its own in the browser's
/// history, and closes pages when the browser goes back.
///
/// Flutter's own handling keeps the whole app in one entry. A phone
/// browser's back swipe slides the page away to show a picture of the
/// entry before, and for a single-entry app that is the empty page from
/// before it loaded. With an entry per page the picture is the screen
/// being gone back to.
class _BrowserHistory extends NavigatorObserver {
  _BrowserHistory() {
    // Flutter's handling off, so there is one owner of the history.
    setUrlStrategy(null);
    _history.replaceState(_entry(0), '');
    web.window.addEventListener('popstate', _onPopState.toJS);
  }

  static web.History get _history => web.window.history;

  /// Tells this launch's entries from ones left by an earlier load of the
  /// page, whose pages are gone.
  final _launch = DateTime.now().microsecondsSinceEpoch;

  /// The pages open above the first, bottom to top. Entry n in the
  /// history is the app with n of them open.
  final _open = <Route<dynamic>>[];

  /// History moves this class asked for, whose `popstate` isn't news.
  int _expected = 0;

  /// Set while closing a page because the browser went back, when the
  /// history has already moved.
  bool _following = false;

  JSAny _entry(int depth) => '$_launch:$depth'.toJS;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute == null) return;
    _open.add(route);
    _history.pushState(_entry(_open.length), '');
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _closed(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _closed(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _open.indexOf(oldRoute);
    if (index != -1 && newRoute != null) _open[index] = newRoute;
  }

  void _closed(Route<dynamic> route) {
    if (!_open.remove(route) || _following) return;
    _expected++;
    _history.back();
  }

  void _onPopState(web.PopStateEvent event) {
    if (_expected > 0) {
      _expected--;
      return;
    }
    final state = (event.state as JSString?)?.toDart.split(':');
    if (state == null || state.first != '$_launch') return;
    final depth = int.parse(state.last);

    // Forward, to a page that's been closed: there's nothing to reopen it
    // from, so stay put.
    if (depth > _open.length) {
      _expected++;
      _history.go(_open.length - depth);
      return;
    }
    _following = true;
    while (_open.length > depth) {
      final route = _open.last;
      // A page goes at once: the browser has already animated the move. A
      // dialog or sheet pops, since whatever opened it awaits its result.
      route is PageRoute ? navigator!.removeRoute(route) : navigator!.pop();
      if (_open.isNotEmpty && identical(_open.last, route)) break;
    }
    _following = false;
  }
}
