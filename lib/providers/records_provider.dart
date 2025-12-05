import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/itv_record.dart';

/// State notifier for managing ITV records
class RecordsNotifier extends StateNotifier<List<ITVRecord>> {
  RecordsNotifier() : super([]);
  
  void addRecords(List<ITVRecord> newRecords) {
    state = [...state, ...newRecords];
  }
  
  void updateRecord(int index, ITVRecord updatedRecord) {
    final newState = [...state];
    newState[index] = updatedRecord;
    state = newState;
  }
  
  void clearRecords() {
    state = [];
  }
  
  void updateKmInt(int index, int kmInt) {
    final record = state[index];
    updateRecord(index, record.copyWith(kmInt: kmInt));
  }
}

/// Provider for ITV records list
final recordsProvider = StateNotifierProvider<RecordsNotifier, List<ITVRecord>>((ref) {
  return RecordsNotifier();
});

/// Provider for calculating totals
final totalsProvider = Provider<Map<String, dynamic>>((ref) {
  final records = ref.watch(recordsProvider);
  
  final totalVehicles = records.length;
  final eligibleCount = records.where((r) => r.elegible).length;
  final totalKmNac = records.where((r) => r.elegible).fold<int>(0, (sum, r) => sum + r.kmNac);
  
  return {
    'totalVehicles': totalVehicles,
    'eligibleCount': eligibleCount,
    'totalKmNac': totalKmNac,
  };
});
