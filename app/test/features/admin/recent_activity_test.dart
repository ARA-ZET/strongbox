import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strong_box/features/admin/providers/dashboard_providers.dart';
import 'package:strong_box/repositories/repository_providers.dart';

/// The dashboard's Recent activity is a short feed — the five newest
/// events, newest first; the full log lives under Reports.
void main() {
  test('recent activity keeps only the five newest events', () async {
    final db = FakeFirebaseFirestore();
    final start = DateTime(2026, 12, 1, 8);
    for (var i = 0; i < 8; i++) {
      await db.collection('auditEvents').doc('e$i').set({
        'tenantId': 'strongbox-default',
        'action': 'jobStarted',
        'entityType': 'job',
        'entityId': 'job-$i',
        'timestamp': Timestamp.fromDate(start.add(Duration(minutes: i))),
      });
    }
    final container = ProviderContainer(
      overrides: [firestoreProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    final events = await container.read(recentActivityProvider.future);

    expect(events.map((e) => e.id), ['e7', 'e6', 'e5', 'e4', 'e3']);
  });
}
