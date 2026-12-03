// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pricing_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$savedPriceIdsHash() => r'693984ce85324034380b180d49f6da885309a58e';

/// Ids already in the live list — used to keep a new entry's id unique.
///
/// Copied from [savedPriceIds].
@ProviderFor(savedPriceIds)
final savedPriceIdsProvider = AutoDisposeProvider<Set<String>>.internal(
  savedPriceIds,
  name: r'savedPriceIdsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$savedPriceIdsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef SavedPriceIdsRef = AutoDisposeProviderRef<Set<String>>;
String _$storedPricePreviewHash() =>
    r'ac5e551e05ca85b5ea13da502196811ff2bdc493';

/// Items already in storage on older prices than the list's: what a price
/// notice would change. Asked again whenever the list is saved.
///
/// Copied from [storedPricePreview].
@ProviderFor(storedPricePreview)
final storedPricePreviewProvider =
    AutoDisposeFutureProvider<PriceNoticeSummary>.internal(
  storedPricePreview,
  name: r'storedPricePreviewProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$storedPricePreviewHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef StoredPricePreviewRef
    = AutoDisposeFutureProviderRef<PriceNoticeSummary>;
String _$pricingEditorHash() => r'b67a8bc7a90aa537428d924fc4164fab964febff';

/// Edits to the shared price list. Each call saves straight to Firestore —
/// there is no draft to lose — so the app updates at once and the website
/// within about five minutes. The change is applied to the latest stored
/// list inside a transaction, every sized box and item is repriced from the
/// per-m³ rate ([PriceCatalog.repriced]), then it is validated; a problem
/// throws [StateError] with the reason and nothing is written.
///
/// Copied from [PricingEditor].
@ProviderFor(PricingEditor)
final pricingEditorProvider = NotifierProvider<PricingEditor, void>.internal(
  PricingEditor.new,
  name: r'pricingEditorProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$pricingEditorHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$PricingEditor = Notifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
