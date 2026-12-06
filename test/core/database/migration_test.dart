import 'package:drift/drift.dart' hide isNull;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../generated_migrations/schema.dart';

void main() {
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  test('upgrading from v1 gives the v2 schema', () async {
    final schema = await verifier.schemaAt(1);
    final db = AppDatabase(schema.newConnection());
    addTearDown(db.close);

    await verifier.migrateAndValidate(db, 2);
  });

  test('upgrading keeps the orders and the queue that v1 had', () async {
    final schema = await verifier.schemaAt(1);
    final old = schema.rawDatabase;
    old.execute('''
      INSERT INTO orders (local_id, customer_uuid, customer_name, status,
        total_cents, sync_status, created_at, updated_at)
      VALUES ('local-1', 'customer-1', 'Mercado Bom Preço Ltda', 'draft',
        5670, 'pending', 1796378400, 1796378400)
    ''');
    old.execute('''
      INSERT INTO sync_queue (order_local_id, operation, payload, attempts)
      VALUES ('local-1', 'create', '{}', 3)
    ''');

    final db = AppDatabase(schema.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 2);

    final order = await db.select(db.orders).getSingle();
    expect(order.localId, 'local-1');
    expect(order.syncStatus, SyncStatus.pending);
    expect(order.total.cents, 5670);
    expect(order.serverSnapshot, isNull);
    expect(order.lastSyncError, isNull);
    final queued = await db.select(db.syncQueue).getSingle();
    expect(queued.orderLocalId, 'local-1');
    expect(queued.attempts, 3);
  });

  test('the new columns take values after the upgrade', () async {
    final schema = await verifier.schemaAt(1);
    final db = AppDatabase(schema.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 2);

    await db.customStatement('''
      INSERT INTO orders (local_id, customer_uuid, customer_name, status,
        total_cents, sync_status, created_at, updated_at, server_snapshot,
        last_sync_error)
      VALUES ('local-1', 'customer-1', 'Mercado Bom Preço Ltda', 'draft',
        5670, 'conflict', 1796378400, 1796378400, '{"version":2}', 'Stale')
    ''');

    final order = await db.select(db.orders).getSingle();
    expect(order.serverSnapshot, '{"version":2}');
    expect(order.lastSyncError, 'Stale');
  });

  test('a new install and an upgraded one have the same index', () async {
    final upgradedSchema = await verifier.schemaAt(1);
    final upgraded = AppDatabase(upgradedSchema.newConnection());
    addTearDown(upgraded.close);
    await verifier.migrateAndValidate(upgraded, 2);

    Future<List<String>> indexes(GeneratedDatabase db) async => [
      for (final row
          in await db
              .customSelect(
                "SELECT name FROM sqlite_master WHERE type = 'index' "
                "AND tbl_name = 'sync_queue' AND name NOT LIKE 'sqlite_%'",
              )
              .get())
        row.read<String>('name'),
    ];

    expect(await indexes(upgraded), ['sync_queue_order_local_id']);
  });
}
