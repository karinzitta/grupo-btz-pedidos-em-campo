import 'package:drift/drift.dart';

class Customers extends Table {
  TextColumn get uuid => text()();
  TextColumn get name => text()();
  TextColumn get document => text()();
  TextColumn get city => text()();
  TextColumn get state => text()();
  TextColumn get phone => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {uuid};
}
