/// Real process execution with real cancellation, where the platform
/// allows it (desktop/PC Mode). On web this resolves to a denying stub.
library;

export 'process_executor_stub.dart'
    if (dart.library.io) 'process_executor_io.dart';
