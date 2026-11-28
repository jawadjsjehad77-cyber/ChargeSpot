// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures, unnecessary_underscores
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
  final f = GlobalKey<FormState>();
  final title = TextEditingController(), description = TextEditingController();
  String type = 'Station issue';
  bool saving = false;
  @override
  void dispose() {
    title.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!f.currentState!.validate() || saving) return;
    setState(() => saving = true);
    try {
      await AppRepository().addReport({
        'title': title.text.trim(),
        'description': '$type: ${description.text.trim()}',
        'status': 'Open',
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not submit report: $e')));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Create report')),
    body: Form(
      key: f,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          DropdownButtonFormField<String>(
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
              final error = InputValidators.requiredText(v);
              if (error != null) return error;
              if (v!.trim().length < 10) return 'Enter at least 10 characters';
              return null;
            },
            decoration: const InputDecoration(labelText: 'Description'),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: saving ? 'Submitting…' : 'Submit report',
            onPressed: saving ? null : save,
          ),
        ],
      ),
    ),
  );
}
