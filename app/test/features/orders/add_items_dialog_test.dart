import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:strong_box/core/constants/price_list.g.dart';
import 'package:strong_box/core/enums/app_enums.dart';
import 'package:strong_box/core/models/job.dart';
import 'package:strong_box/core/providers/price_catalog_provider.dart';
import 'package:strong_box/core/theme/app_theme.dart';
import 'package:strong_box/features/orders/providers/pickup_amend_providers.dart';
import 'package:strong_box/features/orders/widgets/pickup_items_dialogs.dart';
import 'package:strong_box/repositories/booking_repository.dart';
import 'package:strong_box/repositories/repository_providers.dart';

class _FakeBooking implements BookingRepository {
  final calls = <Map<String, Object?>>[];

  @override
  Future<AmendedPickup> amendPickup(
    String jobId, {
    Map<String, int> boxes = const {},
    Map<String, int> loose = const {},
    List<MeasuredItem> measured = const [],
    List<String> removeUnitIds = const [],
    Map<String, String> resize = const {},
    Map<String, (int, int, int)> remeasure = const {},
  }) async {
    calls.add({
      'jobId': jobId,
      'boxes': Map.of(boxes),
      'loose': Map.of(loose),
      'measured': List.of(measured),
      'remeasure': Map.of(remeasure),
    });
    return (unitCount: 3, monthlyZar: 900);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _job = Job(
  id: 'job-1',
  tenantId: 'strongbox-default',
  clientId: 'client-1',
  type: JobType.pickup,
  status: JobStatus.inProgress,
);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<_FakeBooking> pump(WidgetTester tester, PickupEditor editor) async {
    final repo = _FakeBooking();
    tester.view.physicalSize = const Size(420, 2400); // a phone, tall
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        bookingRepositoryProvider.overrideWithValue(repo),
        priceCatalogProvider.overrideWithValue(PriceList.catalog),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: AddPickupItemsDialog(job: _job, editor: editor),
        ),
      ),
    ));
    return repo;
  }

  testWidgets('the client adds boxes from the list, or their own by size',
      (tester) async {
    final repo = await pump(tester, PickupEditor.client);
    expect(find.text('Not on the list? Add it by size'), findsOneWidget);
    expect(find.textContaining('Your driver checks the size'), findsOneWidget);
    expect(find.text('Nothing added yet.'), findsOneWidget);

    final box = PriceList.catalog.activeBoxes.first;
    await tester.tap(find.byTooltip('One more').first);
    await tester.pump();
    await tester.tap(find.byTooltip('One more').first);
    await tester.pump();
    expect(find.textContaining('Adding 2 items'), findsOneWidget);

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(repo.calls.single['jobId'], 'job-1');
    expect(repo.calls.single['boxes'], {box.id: 2});
    expect(repo.calls.single['measured'], isEmpty);
  });

  testWidgets('the driver measures an item that is not on the list',
      (tester) async {
    final repo = await pump(tester, PickupEditor.driver);
    expect(find.text('Not on the list? Measure it'), findsOneWidget);

    await tester.enterText(
        find.widgetWithText(TextField, 'What is it?'), 'Garden bench');
    await tester.enterText(find.widgetWithText(TextField, 'Length'), '200');
    await tester.enterText(find.widgetWithText(TextField, 'Width'), '80');
    await tester.enterText(find.widgetWithText(TextField, 'Height'), '90');
    await tester.pump();
    // 1.44 m³ at the default rate.
    final price = PriceList.catalog.measuredItem.monthlyFor(1.44);
    expect(find.textContaining('1.44 m³ · R$price/month'), findsOneWidget);

    await tester.tap(find.text('Add item'));
    await tester.pump();
    expect(find.text('Garden bench'), findsOneWidget);
    expect(find.textContaining('Adding 1 item ·'), findsOneWidget);

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    final measured = repo.calls.single['measured'] as List<MeasuredItem>;
    expect(measured.single,
        (label: 'Garden bench', lengthCm: 200, widthCm: 80, heightCm: 90));
  });
}
