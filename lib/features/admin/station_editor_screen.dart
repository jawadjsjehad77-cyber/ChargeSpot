// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures
import 'package:flutter/material.dart';
import '../../core/services/app_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

class StationEditorScreen extends StatefulWidget {
  const StationEditorScreen({super.key, this.station});
  final Map<String, dynamic>? station;

  @override
  State<StationEditorScreen> createState() => _StationEditorScreenState();
}

class _StationEditorScreenState extends State<StationEditorScreen> {
  final _form = GlobalKey<FormState>();
  final _repo = AppRepository();
  late final _name = TextEditingController(text: (widget.station?['name'] ?? widget.station?['station_name'] ?? '').toString());
  late final _address = TextEditingController(text: (widget.station?['address'] ?? widget.station?['station_address'] ?? '').toString());
  late final _city = TextEditingController(text: (widget.station?['city'] ?? '').toString());
  late final _operator = TextEditingController(text: (widget.station?['operator'] ?? widget.station?['operator_name'] ?? '').toString());
  late final _lat = TextEditingController(text: (widget.station?['latitude'] ?? '').toString());
  late final _lon = TextEditingController(text: (widget.station?['longitude'] ?? '').toString());
  late String? _id = widget.station?['id']?.toString();
  late bool _saved = widget.station?['managed'] == true;
  bool _busy = false;
  List<Map<String, dynamic>> _ports = [];

  @override
  void initState() {
    super.initState();
    final raw = widget.station?['virtualPorts'];
    if (raw is List) _ports = raw.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  @override
  void dispose() {
    for (final controller in [_name,_address,_city,_operator,_lat,_lon]) {
      controller.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _station() => {
    'id': _id, 'name': _name.text.trim(), 'address': _address.text.trim(), 'city': _city.text.trim(),
    'operator': _operator.text.trim(), 'latitude': double.tryParse(_lat.text.trim()), 'longitude': double.tryParse(_lon.text.trim()),
  };

  Future<void> _reloadPorts() async {
    final rows = await _repo.catalog();
    final row = rows.where((r) => r['id'] == _id).firstOrNull;
    if (mounted) setState(() => _ports = (row?['ports'] as List? ?? []).map((r) => Map<String, dynamic>.from(r as Map)).toList());
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _busy) return;
    setState(() => _busy=true);
    try {
      final id = await _repo.saveStation(_station());
      if (!mounted) return;
      setState(() { _saved=true; _id=id; });
      await _reloadPorts();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Station saved.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save station: $e')));
    } finally {
      if (mounted) setState(() => _busy=false);
    }
  }

  Future<bool> _confirm(String title, String message) async => await showDialog<bool>(context: context,builder: (ctx) => AlertDialog(
    title: Text(title), content: Text(message), actions: [
      TextButton(onPressed: () => Navigator.pop(ctx,false), child: const Text('Cancel')),
      FilledButton(onPressed: () => Navigator.pop(ctx,true), child: const Text('Remove')),
    ],
  )) == true;

  Future<void> _removeStation() async {
    if (_busy || !await _confirm('Remove station?', 'The station and its ports will be hidden from search. Past charging records remain.')) return;
    if (!mounted) return;
    setState(() => _busy=true);
    try {
      await _repo.saveStation(_station(), archive: true);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not remove station: $e')));
    } finally {
      if (mounted) setState(() => _busy=false);
    }
  }

  Future<void> _editPort([Map<String, dynamic>? port]) async {
    if (!_saved || _id == null) return;
    final result = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _PortDialog(port: port));
    if (result == null || !mounted) return;
    setState(() => _busy=true);
    try {
      await _repo.savePort(_id!, result);
      await _reloadPorts();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save charger: $e')));
    } finally {
      if (mounted) setState(() => _busy=false);
    }
  }

  Future<void> _removePort(Map<String, dynamic> port) async {
    if (_id == null || !await _confirm('Remove charger?', 'A charger with active reservations cannot be removed.')) return;
    if (!mounted) return;
    setState(() => _busy=true);
    try {
      await _repo.savePort(_id!, port, archive: true);
      await _reloadPorts();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not remove charger: $e')));
    } finally {
      if (mounted) setState(() => _busy=false);
    }
  }

  Widget _field(TextEditingController text,String label,{String? Function(String?)? validator, bool numeric=false}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextFormField(controller: text, decoration: InputDecoration(labelText: label), validator: validator, keyboardType: numeric? const TextInputType.numberWithOptions(decimal:true,signed:true):TextInputType.text),
  );

  String? _coordinate(String? value, double limit) {
    final v = double.tryParse(value ?? '');
    return v == null || !v.isFinite || v.abs() > limit ? 'Enter a valid coordinate' : null;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Manage station')),
    body: ListView(padding: const EdgeInsets.all(18), children: [
      const Text('Station information', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppTheme.navy)),
      const SizedBox(height: 12),
      Form(key:_form,child: Column(children: [
        _field(_name,'Station name',validator:(v)=>v==null||v.trim().isEmpty?'Enter station name':null),
        _field(_address,'Address'), _field(_city,'City'), _field(_operator,'Operator'),
        _field(_lat,'Latitude',numeric:true,validator:(v)=>_coordinate(v,90)),
        _field(_lon,'Longitude',numeric:true,validator:(v)=>_coordinate(v,180)),
      ])),
      FilledButton.icon(onPressed:_busy?null:_save,icon:const Icon(Icons.save),label:const Text('Save station')),
      if (_busy) const LinearProgressIndicator(),
      const SizedBox(height: 18),
      Row(children: [
        const Expanded(child: Text('Virtual charger ports',style:TextStyle(fontSize:17,fontWeight:FontWeight.w800,color:AppTheme.navy))),
        TextButton.icon(onPressed:_saved&&!_busy?()=>_editPort():null,icon:const Icon(Icons.add),label:const Text('Add port')),
      ]),
      if (!_saved) const InfoCard(child: Text('Save the station before registering individual virtual chargers.')),
      if (_saved && _ports.isEmpty) const InfoCard(child: Text('No virtual ports registered. Add a charger to make this station bookable.')),
      ..._ports.map((port)=>Card(
        margin:const EdgeInsets.only(bottom:8),
        child:ListTile(
          leading:const Icon(Icons.ev_station,color:AppTheme.greenDark),
          title:Text('${port['label']} · ${port['connector']}'),
          subtitle:Text('${port['power_kw']} kW · SAR ${port['price_per_kwh']}/kWh\n${port['availability'] ?? port['sensor_status']} (virtual)'),
          isThreeLine:true,
          onTap:_busy?null:()=>_editPort(port),
          trailing:IconButton(onPressed:_busy?null:()=>_removePort(port),icon:const Icon(Icons.delete_outline,color:AppTheme.danger),tooltip:'Remove charger'),
        ),
      )),
      const SizedBox(height:12),
      const Text('Virtual sensor state can be changed to available, occupied or out of service. These changes are reflected in ChargeSpot bookings; no physical hardware is connected.',style:TextStyle(color:AppTheme.muted,fontSize:11)),
      if (_id != null) ...[
        const SizedBox(height:12),
        OutlinedButton.icon(onPressed:_busy?null:_removeStation,icon:const Icon(Icons.delete_outline,color:AppTheme.danger),label:const Text('Remove station')),
      ],
    ]),
  );
}
class _PortDialog extends StatefulWidget {
  const _PortDialog({this.port});
  final Map<String, dynamic>? port;
  @override
  State<_PortDialog> createState()=>_PortDialogState();
}
class _PortDialogState extends State<_PortDialog> {
  final _form=GlobalKey<FormState>();
  late final _label=TextEditingController(text:widget.port?['label']?.toString()??'Port 1');
  late final _connector=TextEditingController(text:widget.port?['connector']?.toString()??'CCS2');
  late final _power=TextEditingController(text:widget.port?['power_kw']?.toString()??'50');
  late final _price=TextEditingController(text:widget.port?['price_per_kwh']?.toString()??'1.00');
  late String _status=widget.port?['sensor_status']?.toString()??'available';
  @override
  void dispose(){for(final c in [_label,_connector,_power,_price]) {c.dispose();} super.dispose();}
  String? _number(String? raw,double min,double max){final n=double.tryParse(raw??'');return n==null||!n.isFinite||n<min||n>max?'Enter a value from $min to $max':null;}
  @override
  Widget build(BuildContext context)=>AlertDialog(
    title:Text(widget.port==null?'Register charger':'Edit charger'),
    content:SingleChildScrollView(child:Form(key:_form,child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextFormField(controller:_label,decoration:const InputDecoration(labelText:'Port label'),validator:(v)=>v==null||v.trim().isEmpty?'Required':null),
      const SizedBox(height:8),
      TextFormField(controller:_connector,decoration:const InputDecoration(labelText:'Connector (e.g. CCS2 / DC)'),validator:(v)=>v==null||v.trim().isEmpty?'Required':null),
      const SizedBox(height:8),
      TextFormField(controller:_power,decoration:const InputDecoration(labelText:'Power (kW)'),keyboardType:const TextInputType.numberWithOptions(decimal:true),validator:(v)=>_number(v,0.1,500)),
      const SizedBox(height:8),
      TextFormField(controller:_price,decoration:const InputDecoration(labelText:'Simulated SAR/kWh'),keyboardType:const TextInputType.numberWithOptions(decimal:true),validator:(v)=>_number(v,0,100)),
      const SizedBox(height:8),
      DropdownButtonFormField<String>(initialValue:_status,decoration:const InputDecoration(labelText:'Virtual sensor state'),items:const [
        DropdownMenuItem(value:'available',child:Text('Available')),
        DropdownMenuItem(value:'occupied',child:Text('Occupied')),
        DropdownMenuItem(value:'out_of_service',child:Text('Out of service')),
      ],onChanged:(v){if(v!=null)setState(()=>_status=v);}),
    ]))),
    actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),FilledButton(onPressed:(){
      if(!_form.currentState!.validate())return;
      Navigator.pop(context,{'id':widget.port?['id'],'label':_label.text.trim(),'connector':_connector.text.trim(),'power_kw':double.parse(_power.text),'price_per_kwh':double.parse(_price.text),'sensor_status':_status});
    },child:const Text('Save charger'))],
  );
}
