import 'package:flutter/material.dart';

import 'app.dart';
import 'services/firebase_boot.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseBoot.init();
  runApp(const ReparteApp());
}
