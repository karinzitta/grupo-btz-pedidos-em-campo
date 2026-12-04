import 'package:field_orders/core/network/api_client.dart';
import 'package:field_orders/core/storage/credential_store.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'api_client_provider.g.dart';

@Riverpod(keepAlive: true)
ApiClient apiClient(Ref ref) {
  final store = ref.watch(credentialStoreProvider);
  return ApiClient(apiKey: store.readApiKey, token: store.readToken);
}
