import 'package:material_ui/material_ui.dart';

class FieldOrdersApp extends StatelessWidget {
  const FieldOrdersApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Field Orders',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      home: const Scaffold(body: Center(child: Text('Field Orders'))),
    );
  }
}
