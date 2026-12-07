// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'conflict_resolver.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(orderConflict)
final orderConflictProvider = OrderConflictFamily._();

final class OrderConflictProvider
    extends
        $FunctionalProvider<
          AsyncValue<OrderConflict>,
          OrderConflict,
          FutureOr<OrderConflict>
        >
    with $FutureModifier<OrderConflict>, $FutureProvider<OrderConflict> {
  OrderConflictProvider._({
    required OrderConflictFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'orderConflictProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$orderConflictHash();

  @override
  String toString() {
    return r'orderConflictProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<OrderConflict> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<OrderConflict> create(Ref ref) {
    final argument = this.argument as String;
    return orderConflict(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is OrderConflictProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$orderConflictHash() => r'dd2a7e3e57ee66777b3794921ed519c0e3878ae5';

final class OrderConflictFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<OrderConflict>, String> {
  OrderConflictFamily._()
    : super(
        retry: null,
        name: r'orderConflictProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  OrderConflictProvider call(String localId) =>
      OrderConflictProvider._(argument: localId, from: this);

  @override
  String toString() => r'orderConflictProvider';
}

@ProviderFor(conflictResolver)
final conflictResolverProvider = ConflictResolverProvider._();

final class ConflictResolverProvider
    extends
        $FunctionalProvider<
          ConflictResolver,
          ConflictResolver,
          ConflictResolver
        >
    with $Provider<ConflictResolver> {
  ConflictResolverProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'conflictResolverProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$conflictResolverHash();

  @$internal
  @override
  $ProviderElement<ConflictResolver> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ConflictResolver create(Ref ref) {
    return conflictResolver(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ConflictResolver value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ConflictResolver>(value),
    );
  }
}

String _$conflictResolverHash() => r'fe5980655655f3866e6d44859b342e71aa3a1bf7';
