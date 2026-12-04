// Stored by name, so the order of the values can change without a migration.
enum OrderStatus { draft, sent, invoiced }

enum SyncStatus { synced, pending, conflict }

enum SyncOperation { create, update, status, delete }
