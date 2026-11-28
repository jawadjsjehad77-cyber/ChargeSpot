// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/services/app_repository.dart';
import '../../core/validators/input_validators.dart';
import '../../core/widgets/app_widgets.dart';

class CreateReportScreen extends StatefulWidget {
  const CreateReportScreen({super.key});
  @override
  State<CreateReportScreen> createState() => _CreateReportScreenState();
}

class _CreateReportScreenState extends State<CreateReportScreen> {
  final f = GlobalKey<FormState>(),
      title = TextEditingController(),
      description = TextEditingController();
  String type = 'Station issue';
  @override
  void dispose() {
    title.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!f.currentState!.validate()) return;
    await AppRepository().addReport({
      'title': title.text.trim(),
      'description': description.text.trim(),
      'type': type,
      'status': 'Open',
      'createdAt': DateTime.now().toIso8601String(),
    });
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Create report')),
    body: Form(
      key: f,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          DropdownButtonFormField(
            initialValue: type,
            items: const [
              DropdownMenuItem(
                value: 'Station issue',
                child: Text('Station issue'),
              ),
              DropdownMenuItem(
                value: 'Location or directions',
                child: Text('Location or directions'),
              ),
              DropdownMenuItem(
                value: 'App feedback',
                child: Text('App feedback'),
              ),
            ],
            onChanged: (v) => setState(() => type = v!),
            decoration: const InputDecoration(labelText: 'Category'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: title,
            validator: InputValidators.requiredText,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: description,
            minLines: 4,
            maxLines: 6,
            validator: (v) {
              final e = InputValidators.requiredText(v);
              if (e != null) return e;
              if (v!.trim().length < 10) return 'Enter at least 10 characters';
              return null;
            },
            decoration: const InputDecoration(labelText: 'Description'),
          ),
          const SizedBox(height: 20),
          PrimaryButton(label: 'Submit report', onPressed: save),
        ],
      ),
    ),
  );
}
