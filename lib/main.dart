import 'package:flutter/material.dart';

import 'app/smart_grocery_app.dart';

export 'app/smart_grocery_app.dart' show SmartGroceryApp;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SmartGroceryApp());
}
