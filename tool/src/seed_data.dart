typedef Payload = Map<String, Object?>;

const demoPassword = 'FieldOrders1';

class SeedResource {
  const SeedResource({
    required this.label,
    required this.path,
    required this.keyField,
    required this.normalizeKey,
    required this.payloads,
  });

  final String label;
  final String path;

  /// The field the API enforces as unique, used to skip what already exists.
  final String keyField;
  final String Function(String) normalizeKey;
  final List<Payload> payloads;
}

String _email(String value) => value.trim().toLowerCase();

// The API accepts a CNPJ with or without mask and may return either form.
String _document(String value) =>
    value.replaceAll(RegExp('[^0-9A-Za-z]'), '').toUpperCase();

String _sku(String value) => value.trim().toUpperCase();

const seedResources = <SeedResource>[
  SeedResource(
    label: 'user',
    path: '/candidate/users',
    keyField: 'email',
    normalizeKey: _email,
    payloads: [
      {
        'name': 'Alex Admin',
        'email': 'admin@example.com',
        'password': demoPassword,
        'type': 'admin',
      },
      {
        'name': 'Sam Seller',
        'email': 'seller@example.com',
        'password': demoPassword,
        'type': 'seller',
      },
    ],
  ),
  SeedResource(
    label: 'customer',
    path: '/candidate/customers',
    keyField: 'document',
    normalizeKey: _document,
    payloads: [
      {
        'name': 'Mercado Bom Preço Ltda',
        'document': '12.345.678/0001-95',
        'city': 'Londrina',
        'state': 'PR',
        'phone': '43987654321',
      },
      {
        'name': 'Padaria Pão Quente Ltda',
        'document': '23.456.789/0001-95',
        'city': 'Cambé',
        'state': 'PR',
        'phone': '4333219900',
      },
      {
        'name': 'Distribuidora Sol Nascente Ltda',
        'document': '34.567.890/0001-30',
        'city': 'Maringá',
        'state': 'PR',
        'phone': '44991234567',
      },
      {
        'name': 'Empório Vale Verde Ltda',
        'document': '45.678.901/0001-75',
        'city': 'Curitiba',
        'state': 'PR',
        'phone': '41998765432',
      },
      {
        'name': 'Atacado Três Irmãos Ltda',
        'document': '56.789.012/0001-00',
        'city': 'São Paulo',
        'state': 'SP',
        'phone': '1132145678',
      },
      {
        'name': 'Lanchonete Esquina Ltda',
        'document': '67.890.123/0001-16',
        'city': 'Rolândia',
        'state': 'PR',
        'phone': null,
      },
    ],
  ),
  SeedResource(
    label: 'product',
    path: '/candidate/products',
    keyField: 'sku',
    normalizeKey: _sku,
    payloads: [
      {
        'sku': 'CAFE-500',
        'name': 'Café Torrado 500g',
        'unit': 'UN',
        'price': 18.9,
      },
      {
        'sku': 'ACUCAR-5KG',
        'name': 'Açúcar Refinado 5kg',
        'unit': 'UN',
        'price': 24.5,
      },
      {
        'sku': 'ARROZ-1KG',
        'name': 'Arroz Branco 1kg',
        'unit': 'UN',
        'price': 6.75,
      },
      {
        'sku': 'FEIJAO-CX',
        'name': 'Caixa de Feijão Preto (12 x 1kg)',
        'unit': 'BOX',
        'price': 84.0,
      },
      {
        'sku': 'OLEO-900',
        'name': 'Óleo de Soja 900ml',
        'unit': 'UN',
        'price': 7.35,
      },
      {
        'sku': 'FARINHA-KG',
        'name': 'Farinha de Trigo (granel)',
        'unit': 'KG',
        'price': 4.2,
      },
      {
        'sku': 'MACARRAO-500',
        'name': 'Espaguete 500g',
        'unit': 'UN',
        'price': 4.99,
      },
      {
        'sku': 'SAL-1KG',
        'name': 'Sal de Cozinha 1kg',
        'unit': 'UN',
        'price': 2.45,
        'active': false,
      },
    ],
  ),
];
