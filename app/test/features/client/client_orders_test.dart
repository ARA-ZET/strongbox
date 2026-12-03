import 'package:flutter_test/flutter_test.dart';
import 'package:strong_box/core/enums/app_enums.dart';
import 'package:strong_box/core/models/invoice.dart';
import 'package:strong_box/core/models/job.dart';
import 'package:strong_box/core/models/storage_unit.dart';
import 'package:strong_box/features/billing/utils/invoice_status.dart';
import 'package:strong_box/features/client/utils/client_orders.dart';

const _t = 'strongbox-default';
final _now = DateTime(2026, 11, 10, 9);

Job _job(
  String id, {
  JobType type = JobType.pickup,
  JobStatus status = JobStatus.scheduled,
  List<String> units = const [],
  DateTime? date,
  DateTime? departedAt,
  DateTime? arrivedAt,
  String? driverName,
}) => Job(
  id: id,
  tenantId: _t,
  clientId: 'c1',
  type: type,
  status: status,
  storageUnitIds: units,
  scheduledDate: date,
  departedAt: departedAt,
  arrivedAt: arrivedAt,
  driverName: driverName,
);

StorageUnit _unit(
  String id, {
  StorageStatus status = StorageStatus.pendingPickup,
  List<String> photos = const [],
}) => StorageUnit(
  id: id,
  tenantId: _t,
  clientId: 'c1',
  status: status,
  photoIds: photos,
);

void main() {
  test('items not there at the door drop out of the order and its counts',
      () {
    final job = _job(
      'p1',
      status: JobStatus.collected,
      units: const ['u1', 'u2', 'u3'],
    ).copyWith(
      scannedUnitIds: const ['u1', 'u2'],
      notCollectedUnitIds: const ['u3'],
      receivedUnitIds: const ['u1'],
    );
    expect(orderTitle(job), 'Pickup · 2 items');
    expect(orderNextStep(job), contains('(1/2)'));
    expect(orderSteps(job).last.note, '1 of 2 checked in');
  });

  test('a supply drop-off has one name everywhere', () {
    final drop = _job('d1', type: JobType.supplyDrop);
    expect(orderTitle(drop), startsWith('${JobType.supplyDrop.label} · '));
    expect(JobType.supplyDrop.label, 'Supply drop-off');
  });

  test('an invoice to-do offers paying online as well as EFT', () {
    final todos = clientTodos(
      jobs: const [],
      units: const [],
      invoices: [
        Invoice(
          id: 'i1',
          tenantId: _t,
          clientId: 'c1',
          reference: 'INV-1',
          amount: 250,
          status: PaymentStatus.open,
          dueAt: _now.add(const Duration(days: 3)),
        ),
      ],
      now: _now,
    );
    expect(todos.single.detail, contains('pay online or by EFT'));
  });

  test('an item says which way it is moving', () {
    final coming = _unit('u1', status: StorageStatus.inTransit);
    final going = coming.copyWith(receivedAt: DateTime(2026, 9, 1));
    expect(coming.statusLabel, 'In transit');
    expect(going.isOutForDelivery, isTrue);
    expect(going.statusLabel, 'Out for delivery');
    expect(_unit('u2', status: StorageStatus.pendingDelivery).statusLabel,
        'Delivery booked');
    expect(_unit('u3').statusLabel, 'Awaiting pickup');
  });

  test('My Storage holds what is with us; the rest lives on orders', () {
    expect(
      [for (final s in StorageStatus.values) if (s.isInMyStorage) s],
      [
        StorageStatus.inTransit,
        StorageStatus.inStorage,
        StorageStatus.pendingDelivery,
      ],
    );
  });

  group('orders', () {
    test('active soonest first, past newest first', () {
      final jobs = [
        _job('late', date: DateTime(2026, 11, 20)),
        _job('soon', date: DateTime(2026, 11, 12)),
        _job('undated', status: JobStatus.pendingConfirmation),
        _job('old', status: JobStatus.completed, date: DateTime(2026, 10, 1)),
        _job(
          'newer',
          status: JobStatus.cancelled,
          date: DateTime(2026, 10, 20),
        ),
      ];
      expect(activeOrders(jobs).map((j) => j.id), ['soon', 'late', 'undated']);
      expect(pastOrders(jobs).map((j) => j.id), ['newer', 'old']);
    });

    test('status in the client\'s words', () {
      expect(
        orderStatusLabel(_job('a', status: JobStatus.pendingConfirmation)),
        'Awaiting confirmation',
      );
      expect(
        orderStatusLabel(
          _job('a', status: JobStatus.inProgress, departedAt: _now),
        ),
        'On the way',
      );
      expect(
        orderStatusLabel(_job('a', status: JobStatus.completed)),
        'In storage',
      );
      expect(
        orderStatusLabel(
          _job('a', type: JobType.delivery, status: JobStatus.completed),
        ),
        'Delivered',
      );
      expect(orderTitle(_job('a', units: ['u1', 'u2'])), 'Pickup · 2 items');
    });

    test('a pickup\'s timeline runs to "In storage"', () {
      final steps = orderSteps(
        _job('a', status: JobStatus.collected, units: ['u1', 'u2']),
      );
      expect(steps.map((s) => s.label), [
        'Requested',
        'Confirmed',
        'Driver on the way',
        'Driver arrived',
        'Collected',
        'In storage',
      ]);
      expect(steps.map((s) => s.done), [true, true, true, true, true, false]);
      expect(steps.last.note, '0 of 2 checked in');
    });

    test('a cancelled order ends at Cancelled', () {
      final steps = orderSteps(_job('a', status: JobStatus.cancelled));
      expect(steps.map((s) => s.label), ['Requested', 'Cancelled']);
    });
  });

  group('to-dos', () {
    test('driver at the door, then money, then packing', () {
      final todos = clientTodos(
        jobs: [
          _job(
            'pickup',
            units: ['u1', 'u2', 'u3'],
            date: DateTime(2026, 11, 12),
          ),
          _job(
            'delivery',
            type: JobType.delivery,
            status: JobStatus.inProgress,
            departedAt: _now,
            driverName: 'Thabo',
          ),
        ],
        units: [
          _unit('u1', photos: ['p1']),
          _unit('u2'),
          _unit('u3', status: StorageStatus.inTransit),
        ],
        invoices: [
          Invoice(
            id: 'i1',
            tenantId: _t,
            clientId: 'c1',
            reference: 'SB-123',
            amount: 590,
            dueAt: DateTime(2026, 11, 7),
          ),
          const Invoice(
            id: 'i2',
            tenantId: _t,
            clientId: 'c1',
            amount: 100,
            status: PaymentStatus.paid,
          ),
        ],
        now: _now,
      );
      expect(todos.map((t) => t.kind), [
        TodoKind.live,
        TodoKind.invoice,
        TodoKind.packing,
      ]);
      expect(todos[0].title, 'Thabo is on the way');
      expect(todos[0].route, '/client/orders/delivery');
      expect(todos[1].title, 'Invoice SB-123 is overdue');
      expect(todos[1].urgent, isTrue);
      // u3 is already collected — two left to pack, one photographed.
      expect(todos[2].title, 'Get 2 items ready for Thu 12 Nov');
      expect(todos[2].detail, contains('1 of 2 done'));
    });

    test('nothing to do when all is quiet', () {
      expect(
        clientTodos(
          jobs: [_job('done', status: JobStatus.completed)],
          units: [_unit('u1', status: StorageStatus.inStorage)],
          invoices: const [],
          now: _now,
        ),
        isEmpty,
      );
    });
  });

  test('a contract sent to the phone is the first to-do, in place of the '
      'driver at the door', () {
    final atDoor = _job('p1',
            status: JobStatus.inProgress,
            units: ['u1'],
            departedAt: _now,
            arrivedAt: _now,
            driverName: 'Sipho')
        .copyWith(scannedUnitIds: const ['u1'], contractSentAt: _now);
    final todos = clientTodos(
      jobs: [atDoor],
      units: [_unit('u1', status: StorageStatus.inTransit)],
      invoices: const [],
      now: _now,
    );
    expect(todos.map((t) => t.kind), [TodoKind.signContract]);
    expect(todos.single.title, 'Sign your storage contract');
    expect(todos.single.route, '/client/orders/p1/contract');
    expect(todos.single.urgent, isTrue);
    expect(orderNextStep(atDoor), contains('Sign your storage contract'));
    // Signed: back to the driver at the door.
    final signed = atDoor.copyWith(clientSignedAt: _now);
    expect(signed.contractAwaitingClient, isFalse);
    expect(
      clientTodos(jobs: [signed], units: const [], invoices: const [],
              now: _now)
          .map((t) => t.kind),
      [TodoKind.live],
    );
    // A cancelled job never asks for a signature.
    expect(atDoor.copyWith(status: JobStatus.cancelled).contractAwaitingClient,
        isFalse);
  });

  group('invoices on orders', () {
    Invoice invoice(String id,
            {PaymentStatus status = PaymentStatus.open,
            DateTime? due,
            DateTime? paidAt,
            String? paidBy,
            String? note}) =>
        Invoice(
          id: id,
          tenantId: _t,
          clientId: 'c1',
          reference: 'INV-$id',
          amount: 100,
          status: status,
          dueAt: due,
          paidAt: paidAt,
          paidBy: paidBy,
          paymentNote: note,
        );

    test('statuses read Unpaid, Overdue, Paid, Void', () {
      String label(Invoice i) => invoiceStatus(i, _now).label;
      expect(label(invoice('a', due: DateTime(2026, 11, 20))), 'Unpaid');
      expect(invoiceStatus(invoice('a', due: DateTime(2026, 11, 20)), _now)
          .chip, 'open');
      expect(label(invoice('b', due: DateTime(2026, 11, 1))), 'Overdue');
      expect(invoiceStatus(invoice('b', due: DateTime(2026, 11, 1)), _now)
          .chip, 'pastDue');
      expect(label(invoice('c', status: PaymentStatus.paid)), 'Paid');
      expect(label(invoice('d', status: PaymentStatus.voided)), 'Void');
    });

    test("an order's invoice is the one its sign-off raised", () {
      final invoices = [
        invoice('c1_2026-11-01'),
        invoice('c1_2026-11-05_p1'),
        invoice('c1_2026-11-06'),
      ];
      // Stamped on the job…
      expect(
          invoiceForOrder(
                  _job('p9').copyWith(invoicedIn: 'c1_2026-11-06'), invoices)
              ?.id,
          'c1_2026-11-06');
      // …or, before pickups were stamped, by the id it ends in.
      expect(invoiceForOrder(_job('p1'), invoices)?.id, 'c1_2026-11-05_p1');
      expect(invoiceForOrder(_job('p2'), invoices), isNull);
    });

    test('receipts: paid invoices, latest payment first; how it was paid',
        () {
      final receipts = receiptsFrom([
        invoice('old', status: PaymentStatus.paid,
            paidAt: DateTime(2026, 10, 1), note: 'FNB 1 Oct'),
        invoice('open'),
        invoice('new', status: PaymentStatus.paid,
            paidAt: DateTime(2026, 11, 2), paidBy: 'paystack'),
        invoice('void', status: PaymentStatus.voided),
      ]);
      expect(receipts.map((i) => i.id), ['new', 'old']);
      expect(paymentMethodLabel(receipts[0]), 'Paid online');
      expect(paymentMethodLabel(receipts[1]), 'FNB 1 Oct');
      expect(paymentMethodLabel(invoice('x', status: PaymentStatus.paid)),
          'EFT');
    });

    test('the latest order is the newest pickup or delivery, cancelled '
        'and supply drop-offs aside', () {
      Job placed(String id, DateTime at,
              {JobType type = JobType.pickup,
              JobStatus status = JobStatus.completed}) =>
          _job(id, type: type, status: status).copyWith(createdAt: at);
      expect(latestOrder(const []), isNull);
      expect(
        latestOrder([
          placed('old', DateTime(2026, 10, 1)),
          placed('new', DateTime(2026, 11, 1), type: JobType.delivery),
          placed('drop', DateTime(2026, 11, 3), type: JobType.supplyDrop),
          placed('gone', DateTime(2026, 11, 4),
              status: JobStatus.cancelled),
        ])?.id,
        'new',
      );
    });
  });

  test('balance due adds open invoices and flags overdue', () {
    final balance = balanceDue([
      Invoice(
        id: 'a',
        tenantId: _t,
        clientId: 'c1',
        amount: 100,
        dueAt: DateTime(2026, 11, 20),
      ),
      Invoice(
        id: 'b',
        tenantId: _t,
        clientId: 'c1',
        amount: 50,
        dueAt: DateTime(2026, 11, 1),
      ),
      const Invoice(
        id: 'c',
        tenantId: _t,
        clientId: 'c1',
        amount: 999,
        status: PaymentStatus.voided,
      ),
    ], _now);
    expect(balance.due, 150);
    expect(balance.overdue, isTrue);
    expect(balance.nextDue, DateTime(2026, 11, 1));
    expect(invoiceMonthLabel('2026-11'), 'November 2026');
  });

  group('cancelling', () {
    test('pickups and deliveries can be cancelled until the driver starts',
        () {
      for (final type in [JobType.pickup, JobType.delivery]) {
        for (final status in [
          JobStatus.pendingConfirmation,
          JobStatus.scheduled,
          JobStatus.assigned,
        ]) {
          expect(canCancelOrder(_job('j', type: type, status: status)), isTrue,
              reason: '$type $status');
        }
        for (final status in [
          JobStatus.inProgress,
          JobStatus.collected,
          JobStatus.completed,
          JobStatus.cancelled,
        ]) {
          expect(canCancelOrder(_job('j', type: type, status: status)), isFalse,
              reason: '$type $status');
        }
      }
      // A supply drop-off goes with its pickup.
      expect(canCancelOrder(_job('s', type: JobType.supplyDrop)), isFalse);
    });

    test('a supplies-first pickup, until the supplies are out', () {
      final pickup = _job('p', units: const ['u1']);
      Job drop(JobStatus status) =>
          _job('s', type: JobType.supplyDrop, status: status);
      expect(canCancelOrder(pickup, linked: drop(JobStatus.assigned)), isTrue);
      expect(canCancelOrder(pickup, linked: drop(JobStatus.cancelled)), isTrue);
      expect(canCancelOrder(pickup, linked: drop(JobStatus.inProgress)),
          isFalse);
      expect(canCancelOrder(pickup, linked: drop(JobStatus.completed)),
          isFalse);
    });

    test('the client is told what cancelling does, and that they did it', () {
      expect(
        cancelOrderEffect(_job('d', type: JobType.delivery, units: ['u1'])),
        'Your item stays in storage and keeps its monthly rate.',
      );
      expect(
        cancelOrderEffect(
            _job('d', type: JobType.delivery, units: ['u1', 'u2'])),
        'Your 2 items stay in storage and keep their monthly rate.',
      );
      expect(
        cancelOrderEffect(
            _job('p', units: ['u1', 'u2']).copyWith(linkedJobId: 's')),
        allOf(contains("won't collect your 2 items"),
            contains('supply drop-off is cancelled too')),
      );
      final cancelled = _job('p', status: JobStatus.cancelled);
      expect(orderNextStep(cancelled.copyWith(cancelledBy: 'client')),
          'You cancelled this order.');
      expect(orderNextStep(cancelled.copyWith(cancelReason: 'Out of area.')),
          'Out of area.');
    });
  });
}