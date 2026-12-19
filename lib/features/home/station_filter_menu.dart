// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Keeps the current filter menu open so users can see and toggle its selections.
class StationFilterMenu extends StatelessWidget {
  const StationFilterMenu({
    super.key,
    required this.connector,
    required this.distance,
    required this.onConnectorChanged,
    required this.onDistanceChanged,
    required this.onReset,
  });

  final String connector;
  final String distance;
  final ValueChanged<String> onConnectorChanged;
  final ValueChanged<String> onDistanceChanged;
  final VoidCallback onReset;

  MenuItemButton _option({
    required String label,
    required bool selected,
    required VoidCallback onPressed,
  }) => MenuItemButton(
    closeOnActivate: false,
    onPressed: onPressed,
    style: MenuItemButton.styleFrom(minimumSize: const Size(240, 44)),
    trailingIcon: selected
        ? Icon(
            Icons.circle,
            key: ValueKey('station-filter-dot-$label'),
            size: 10,
            color: AppTheme.greenDark,
          )
        : const SizedBox(width: 10),
    child: Semantics(selected: selected, child: Text(label)),
  );

  @override
  Widget build(BuildContext context) => MenuAnchor(
    style: const MenuStyle(alignment: Alignment.bottomRight),
    builder: (context, controller, child) => IconButton(
      tooltip: 'Filter stations',
      icon: const Icon(Icons.filter_list),
      onPressed: () {
        if (controller.isOpen) {
          controller.close();
        } else {
          controller.open();
        }
      },
    ),
    menuChildren: [
      _option(
        label: 'Connector: All',
        selected: false,
        onPressed: () => onConnectorChanged('All'),
      ),
      for (final type in ['CCS2', 'Type 2', 'CHAdeMO', 'Tesla / NACS'])
        _option(
          label: 'Connector: $type',
          selected: connector == type,
          onPressed: () =>
              onConnectorChanged(connector == type ? 'All' : type),
        ),
      const Divider(height: 1),
      _option(
        label: 'Distance: Any',
        selected: false,
        onPressed: () => onDistanceChanged('Any'),
      ),
      for (final limit in ['10 km', '20 km'])
        _option(
          label: 'Distance: within $limit',
          selected: distance == limit,
          onPressed: () =>
              onDistanceChanged(distance == limit ? 'Any' : limit),
        ),
      const Divider(height: 1),
      MenuItemButton(
        closeOnActivate: false,
        onPressed: onReset,
        child: const Text('Reset filters'),
      ),
    ],
  );
}
