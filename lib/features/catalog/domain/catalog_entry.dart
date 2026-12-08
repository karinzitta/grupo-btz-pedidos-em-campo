import 'package:field_orders/core/money.dart';

class CatalogCustomer {
  const CatalogCustomer({required this.uuid, required this.name});

  final String uuid;
  final String name;
}

class CatalogProduct {
  const CatalogProduct({
    required this.uuid,
    required this.name,
    required this.price,
  });

  final String uuid;
  final String name;
  final Money price;
}
