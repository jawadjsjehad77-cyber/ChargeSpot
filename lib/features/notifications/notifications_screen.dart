// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Notifications')),
    body: ListView(
      children: const [
        ListTile(
          leading: Icon(Icons.ev_station),
          title: Text('Charger available'),
          subtitle: Text('4 connectors are available at Greenway Hub.'),
        ),
        ListTile(
          leading: Icon(Icons.receipt),
          title: Text('Payment receipt'),
          subtitle: Text('Your recent session receipt is ready.'),
        ),
        ListTile(
          leading: Icon(Icons.waving_hand),
          title: Text('Welcome to ChargeSpot'),
        ),
      ],
    ),
  );
}
