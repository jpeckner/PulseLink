// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'routes.dart';

// **************************************************************************
// GoRouterGenerator
// **************************************************************************

List<RouteBase> get $appRoutes => [$liveRoute, $historyRoute];

RouteBase get $liveRoute => GoRouteData.$route(
  path: '/',
  hasOverriddenOnExit: false,
  factory: $LiveRoute._fromState,
  routes: [
    GoRouteData.$route(
      path: 'find-strap',
      hasOverriddenOnExit: false,
      factory: $StrapPickerRoute._fromState,
    ),
  ],
);

mixin $LiveRoute on GoRouteData {
  static LiveRoute _fromState(GoRouterState state) => const LiveRoute();

  @override
  String get location => GoRouteData.$location('/');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

mixin $StrapPickerRoute on GoRouteData {
  static StrapPickerRoute _fromState(GoRouterState state) =>
      const StrapPickerRoute();

  @override
  String get location => GoRouteData.$location('/find-strap');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $historyRoute => GoRouteData.$route(
  path: '/sessions',
  hasOverriddenOnExit: false,
  factory: $HistoryRoute._fromState,
);

mixin $HistoryRoute on GoRouteData {
  static HistoryRoute _fromState(GoRouterState state) => const HistoryRoute();

  @override
  String get location => GoRouteData.$location('/sessions');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}
