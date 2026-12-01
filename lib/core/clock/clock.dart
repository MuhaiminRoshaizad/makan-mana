import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The time now, for anything that depends on it, such as whether a place
/// is open or how old a location reading is. Tests give it a fixed time.
final Provider<DateTime Function()> clockProvider =
    Provider<DateTime Function()>((Ref ref) => DateTime.now);
