import 'package:flutter/foundation.dart';
import '../models/app_models.dart';
import '../models/backend_exception.dart';

class CapabilityDiagnosticsController extends ChangeNotifier {
  CapabilityDiagnosticsController({required this.fetchDiagnostics});
  final Future<BackendDiagnostics> Function() fetchDiagnostics;
  bool disposed = false;
  BackendDiagnostics? diagnostics;
  String? diagnosticsError;
  bool loadingDiagnostics = false;
  void update(VoidCallback change) {
    if (disposed) return;
    change();
    notifyListeners();
  }

  Future<void> refreshDiagnostics() async {
    if (loadingDiagnostics) return;
    update(() {
      loadingDiagnostics = true;
      diagnosticsError = null;
    });
    try {
      final d = await fetchDiagnostics();
      if (!disposed) update(() => diagnostics = d);
    } on BackendException catch (e) {
      if (!disposed) update(() => diagnosticsError = e.message);
    } catch (e) {
      if (!disposed) update(() => diagnosticsError = e.toString());
    } finally {
      if (!disposed) update(() => loadingDiagnostics = false);
    }
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}
