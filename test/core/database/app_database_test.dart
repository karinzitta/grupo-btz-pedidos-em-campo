import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  final now = DateTime.utc(2026, 12, 4, 10);

  Future<void> insertOrder(String localId, {String? serverUuid}) {
    return db
        .into(db.orders)
        .insert(
          OrdersCompanion.insert(
            localId: localId,
            serverUuid: Value(serverUuid),
            customerUuid: 'customer-1',
            customerName: 'Mercado Bom Preço Ltda',
            status: OrderStatus.draft,
            total: Money.parse('56.70'),
            syncStatus: SyncStatus.pending,
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<void> insertItem(String orderLocalId, {required int position}) {
    return db
        .into(db.orderItems)
        .insert(
          OrderItemsCompanion.insert(
            orderLocalId: orderLocalId,
            productUuid: 'product-1',
            productName: 'Roasted Coffee 500g',
            quantity: 3,
            unitPrice: Money.parse('18.90'),
            total: Money.parse('56.70'),
            position: position,
          ),
        );
  }

  Future<void> queueOperation(String orderLocalId) {
    return db
        .into(db.syncQueue)
        .insert(
          SyncQueueCompanion.insert(
            orderLocalId: orderLocalId,
            operation: SyncOperation.create,
            payload: '{}',
          ),
        );
  }

  test('money round-trips through the database as exact cents', () async {
    await insertOrder('order-1');

    final order = await db.select(db.orders).getSingle();
    final rawCents = await db
        .customSelect('SELECT total_cents FROM orders')
        .map((row) => row.read<int>('total_cents'))
        .getSingle();

    expect(order.total, Money.parse('56.70'));
    expect(rawCents, 5670);
  });

  test('deleting an order removes its items and queued operations', () async {
    await insertOrder('order-1');
    await insertOrder('order-2');
    await insertItem('order-1', position: 1);
    await insertItem('order-2', position: 1);
    await queueOperation('order-1');
    await queueOperation('order-2');

    await (db.delete(
      db.orders,
    )..where((o) => o.localId.equals('order-1'))).go();

    final items = await db.select(db.orderItems).get();
    final queue = await db.select(db.syncQueue).get();
    expect(items.map((i) => i.orderLocalId), ['order-2']);
    expect(queue.map((q) => q.orderLocalId), ['order-2']);
  });

  test('items cannot point to an order that does not exist', () async {
    await expectLater(
      insertItem('missing-order', position: 1),
      throwsA(isA<SqliteException>()),
    );
  });

  test('an order cannot hold two items in the same position', () async {
    await insertOrder('order-1');
    await insertItem('order-1', position: 1);

    await expectLater(
      insertItem('order-1', position: 1),
      throwsA(isA<SqliteException>()),
    );
    await insertItem('order-1', position: 2);
  });

  test(
    'many orders can wait for a server uuid but each uuid is used once',
    () async {
      await insertOrder('order-1');
      await insertOrder('order-2');
      await insertOrder('order-3', serverUuid: 'server-1');

      await expectLater(
        insertOrder('order-4', serverUuid: 'server-1'),
        throwsA(isA<SqliteException>()),
      );
    },
  );

  test('a new queued operation starts with no attempts', () async {
    await insertOrder('order-1');
    await queueOperation('order-1');

    final operation = await db.select(db.syncQueue).getSingle();

    expect(operation.attempts, 0);
    expect(operation.nextAttemptAt, isNull);
    expect(operation.sendingSince, isNull);
  });
}
