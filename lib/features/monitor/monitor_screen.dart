import 'package:material_ui/material_ui.dart';

import '../../models/node_observation.dart';
import '../../models/registered_node.dart';
import '../../ui/agos_colors.dart';
import 'monitor_controller.dart';

enum _NodesFilter { all, sos, delayed }

class _AddNodeSheet extends StatefulWidget {
  const _AddNodeSheet({required this.controller});

  final MonitorController controller;

  @override
  State<_AddNodeSheet> createState() => _AddNodeSheetState();
}

class _AddNodeSheetState extends State<_AddNodeSheet> {
  final _formKey = GlobalKey<FormState>();
  final _idController = TextEditingController();
  final _labelController = TextEditingController();
  String? _submitError;
  bool _saving = false;

  @override
  void dispose() {
    _idController.dispose();
    _labelController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _submitError = null;
    });
    try {
      await widget.controller.addRegisteredNode(
        nodeId: _idController.text,
        label: _labelController.text,
      );
      if (mounted) Navigator.of(context).pop();
    } on FormatException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _submitError = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _submitError = 'Node could not be saved locally.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AgosPalette.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ADD NODE',
                  style: TextStyle(
                    fontFamily: 'Barlow Condensed',
                    fontWeight: FontWeight.w700,
                    fontSize: 26,
                    letterSpacing: 26 * 0.02,
                    color: palette.headerTitle,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Register a life-vest node offline on this device. Signal strength and GPS coordinates appear only after packets are received.',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 13,
                    height: 1.45,
                    color: palette.textMuted,
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _idController,
                  enabled: !_saving,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  style: TextStyle(color: palette.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Node ID',
                    hintText: 'e.g. P01 or A',
                    prefixIcon: Icon(Icons.sensors),
                  ),
                  validator: (value) {
                    final trimmed = (value ?? '').trim();
                    if (trimmed.isEmpty) return 'Enter a node ID.';
                    if (!RegExp(r'^[A-Za-z0-9_-]{1,16}$').hasMatch(trimmed)) {
                      return 'Use 1–16 letters, numbers, hyphens, or underscores.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _labelController,
                  enabled: !_saving,
                  style: TextStyle(color: palette.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Wearer or vest label (optional)',
                    hintText: 'e.g. Crew 1 · Life Vest #1',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                ),
                if (_submitError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _submitError!,
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 13,
                      color: palette.danger,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: _saving ? null : _submit,
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(_saving ? 'Saving…' : 'Save node'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MonitorScreen extends StatefulWidget {
  const MonitorScreen({
    super.key,
    required this.controller,
    required this.onGateway,
  });
  final MonitorController controller;
  final VoidCallback onGateway;

  @override
  State<MonitorScreen> createState() => _MonitorScreenState();
}

class _MonitorScreenState extends State<MonitorScreen> {
  _NodesFilter _filter = _NodesFilter.all;

  Future<void> _openAddNodeSheet(BuildContext context) async {
    final palette = AgosPalette.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: palette.borderBright),
      ),
      builder: (_) => _AddNodeSheet(controller: widget.controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AgosPalette.of(context);
    final controller = widget.controller;
    final now = controller.now;
    final nodes = [...controller.nodes]
      ..sort((a, b) => a.packet.nodeId.compareTo(b.packet.nodeId));
    final registered = controller.registeredNodes;
    final registeredById = {for (final r in registered) r.nodeId: r};
    final activeIds = {for (final n in nodes) n.packet.nodeId};
    final awaitingRegistered = registered
        .where((r) => !activeIds.contains(r.nodeId))
        .toList();

    final delayedNodes = nodes.where((n) => !n.hasCurrentFix(now)).toList();
    final filteredNodes = switch (_filter) {
      _NodesFilter.all => nodes,
      _NodesFilter.sos => const <NodeObservation>[],
      _NodesFilter.delayed => delayedNodes,
    };
    final filteredAwaiting = _filter == _NodesFilter.all
        ? awaitingRegistered
        : const <RegisteredNode>[];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hide setup hero once a gateway is already set up/active.
              if (!controller.isPolling &&
                  controller.status != GatewayStatus.connected) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: palette.borderBright),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ON THE WATER. WITHIN REACH.',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          color: palette.online,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.6,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Every signal matters.',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          color: palette.textPrimary,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _feedLabel(controller),
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          color: palette.textMuted,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: widget.onGateway,
                        icon: const Icon(Icons.bluetooth, size: 18),
                        label: const Text('Set up gateway'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
              ],
              Row(
                children: [
                  Expanded(
                    child: _Metric(
                      value: '${nodes.length}',
                      label: 'Nodes recorded',
                      icon: Icons.sensors,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Metric(
                      value: '${controller.currentFixCount}',
                      label: 'Current GPS fixes',
                      icon: Icons.gps_fixed,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Node readings',
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    controller.isDemo
                        ? 'SIMULATED'
                        : controller.isSavedSnapshot || !controller.isPolling
                        ? 'SAVED / OFFLINE'
                        : 'GATEWAY FEED',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 10.5,
                      color: palette.online,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'GPS and link status · Rescue priorities are not yet reported by the nodes.',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  color: palette.textMuted,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _openAddNodeSheet(context),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add node'),
              ),
              const SizedBox(height: 16),
              if (nodes.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(
                          Icons.sensors_off,
                          size: 38,
                          color: palette.textMuted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Waiting for the first signal',
                          style: TextStyle(
                            fontFamily: 'Barlow',
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Connect to your gateway to receive node readings, or explore a simulated example.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Barlow',
                            color: palette.textMuted,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: controller.showDemo,
                          icon: const Icon(Icons.science_outlined),
                          label: const Text('Explore demo'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                for (final node in nodes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _NodeCard(
                      node: node,
                      now: now,
                      isDemo: controller.isDemo,
                      registeredLabel:
                          registeredById[node.packet.nodeId]?.label,
                    ),
                  ),
              const SizedBox(height: 14),
              Text(
                'AGOS · Autonomous Geolocation for Open-sea Survival',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 11,
                  color: palette.textLabel,
                ),
              ),

              // Tactical NODES directory & filter section at the bottom
              const SizedBox(height: 24),
              Divider(height: 1, color: palette.border),
              const SizedBox(height: 22),
              _TacticalNodesSection(
                allCount: nodes.length + awaitingRegistered.length,
                sosCount: 0,
                delayedCount: delayedNodes.length,
                filter: _filter,
                onFilterChanged: (next) => setState(() => _filter = next),
                updatedLabel: _updatedTimestampLabel(controller),
                filteredNodes: filteredNodes,
                awaitingRegistered: filteredAwaiting,
                registeredById: registeredById,
                onAddNode: () => _openAddNodeSheet(context),
                onRemoveRegistered: (id) => controller.removeRegisteredNode(id),
                now: now,
                isDemo: controller.isDemo,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _updatedTimestampLabel(MonitorController controller) {
    final stamp =
        controller.lastSync ??
        (controller.isDemo ? controller.now : null) ??
        (controller.nodes.isNotEmpty
            ? controller.nodes
                  .map((n) => n.receivedAt)
                  .reduce((a, b) => a.isAfter(b) ? a : b)
            : null);
    if (stamp == null) return 'Updated --:--';
    final local = stamp.toLocal();
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'P.M.' : 'A.M.';
    return 'Updated $hour12:$minute $period';
  }

  String _feedLabel(MonitorController controller) {
    if (controller.isDemo) {
      return 'You are exploring a simulated scene. These readings are not live.';
    }
    return switch (controller.status) {
      GatewayStatus.connected =>
        controller.storageError == null
            ? 'Gateway connected. Readings are saved on this device.'
            : 'Gateway connected. Readings are available for this session.',
      GatewayStatus.connecting =>
        'Contacting the gateway. Waiting for a valid response.',
      GatewayStatus.error => 'Gateway feed interrupted. Previously received readings remain visible.',
      GatewayStatus.disconnected => 'An offline view of your rescue network. Connect a gateway to start receiving readings.',
    };
  }
}

class _TacticalNodesSection extends StatelessWidget {
  const _TacticalNodesSection({
    required this.allCount,
    required this.sosCount,
    required this.delayedCount,
    required this.filter,
    required this.onFilterChanged,
    required this.updatedLabel,
    required this.filteredNodes,
    required this.awaitingRegistered,
    required this.registeredById,
    required this.onAddNode,
    required this.onRemoveRegistered,
    required this.now,
    required this.isDemo,
  });

  final int allCount;
  final int sosCount;
  final int delayedCount;
  final _NodesFilter filter;
  final ValueChanged<_NodesFilter> onFilterChanged;
  final String updatedLabel;
  final List<NodeObservation> filteredNodes;
  final List<RegisteredNode> awaitingRegistered;
  final Map<String, RegisteredNode> registeredById;
  final VoidCallback onAddNode;
  final ValueChanged<String> onRemoveRegistered;
  final DateTime now;
  final bool isDemo;

  @override
  Widget build(BuildContext context) {
    final palette = AgosPalette.of(context);
    const titleFontSize = 32.0;
    const updatedFontSize = 13.5;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'NODES',
                    style: TextStyle(
                      fontFamily: 'Barlow Condensed',
                      fontWeight: FontWeight.w700,
                      fontSize: titleFontSize,
                      letterSpacing: titleFontSize * 0.02, // 2% tracking
                      color: palette.headerTitle,
                    ),
                  ),
                ),
              ),
            ),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  updatedLabel,
                  style: TextStyle(
                    fontFamily: 'Barlow Semi Condensed',
                    fontWeight: FontWeight.w500,
                    fontSize: updatedFontSize,
                    letterSpacing: updatedFontSize * 0.01, // 1% tracking
                    color: palette.isDark
                        ? const Color(0xFFDCE7F0)
                        : palette.textMuted,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _NodesFilterPill(
              label: 'All $allCount',
              selected: filter == _NodesFilter.all,
              onTap: () => onFilterChanged(_NodesFilter.all),
            ),
            _NodesFilterPill(
              label: 'SOS $sosCount',
              selected: filter == _NodesFilter.sos,
              onTap: () => onFilterChanged(_NodesFilter.sos),
            ),
            _NodesFilterPill(
              label: 'Delayed $delayedCount',
              selected: filter == _NodesFilter.delayed,
              onTap: () => onFilterChanged(_NodesFilter.delayed),
            ),
            _AddNodePillButton(onTap: onAddNode),
          ],
        ),
        const SizedBox(height: 18),
        if (filteredNodes.isEmpty && awaitingRegistered.isEmpty)
          _TacticalEmptyCard(
            filter: filter,
            allCount: allCount,
            onAddNode: onAddNode,
          )
        else ...[
          for (final node in filteredNodes)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _TacticalNodeCard(
                node: node,
                now: now,
                isDemo: isDemo,
                registeredLabel: registeredById[node.packet.nodeId]?.label,
              ),
            ),
          for (final reg in awaitingRegistered)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _RegisteredAwaitingCard(
                node: reg,
                onRemove: () => onRemoveRegistered(reg.nodeId),
              ),
            ),
        ],
      ],
    );
  }
}

class _AddNodePillButton extends StatelessWidget {
  const _AddNodePillButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AgosPalette.of(context);
    const buttonFontSize = 14.5;

    return Material(
      color: palette.accent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.add, size: 16, color: Colors.white),
              SizedBox(width: 5),
              Text(
                'Add node',
                style: TextStyle(
                  fontFamily: 'Barlow Semi Condensed',
                  fontWeight: FontWeight.w500,
                  fontSize: buttonFontSize,
                  letterSpacing: buttonFontSize * -0.01,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NodesFilterPill extends StatelessWidget {
  const _NodesFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AgosPalette.of(context);
    const buttonFontSize = 14.5;

    return Material(
      color: selected ? palette.pillSelectedBg : palette.pillBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: selected ? palette.accent : palette.borderBright,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Barlow Semi Condensed',
              fontWeight: FontWeight.w500,
              fontSize: buttonFontSize,
              letterSpacing: buttonFontSize * -0.01, // -1% tracking
              color: palette.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _RegisteredAwaitingCard extends StatelessWidget {
  const _RegisteredAwaitingCard({required this.node, required this.onRemove});

  final RegisteredNode node;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final palette = AgosPalette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.borderBright, width: 1.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      node.nodeId,
                      style: TextStyle(
                        fontFamily: 'Barlow Condensed',
                        fontWeight: FontWeight.w700,
                        fontSize: 25,
                        letterSpacing: 0.5,
                        color: palette.headerTitle,
                      ),
                    ),
                    if (node.label.isNotEmpty)
                      Text(
                        node.label,
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 13,
                          color: palette.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: palette.pillBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: palette.borderBright, width: 1),
                ),
                child: Text(
                  'AWAITING SIGNAL',
                  style: TextStyle(
                    fontFamily: 'Barlow Semi Condensed',
                    fontWeight: FontWeight.w600,
                    fontSize: 11.5,
                    letterSpacing: 0.5,
                    color: palette.textMuted,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Remove node',
                onPressed: onRemove,
                icon: Icon(
                  Icons.delete_outline,
                  size: 19,
                  color: palette.textLabel,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              Expanded(
                child: _TacticalStatColumn(label: 'LAST HOP', value: '—'),
              ),
              Expanded(
                child: _TacticalStatColumn(label: 'SIGNAL', value: '—'),
              ),
              Expanded(
                child: _TacticalStatColumn(label: 'BATTERY', value: 'N/A'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Registered locally · No LoRa packets received yet',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w500,
              fontSize: 13,
              color: palette.textLabel,
            ),
          ),
        ],
      ),
    );
  }
}

class _TacticalEmptyCard extends StatelessWidget {
  const _TacticalEmptyCard({
    required this.filter,
    required this.allCount,
    required this.onAddNode,
  });

  final _NodesFilter filter;
  final int allCount;
  final VoidCallback onAddNode;

  @override
  Widget build(BuildContext context) {
    final palette = AgosPalette.of(context);
    final (title, body) = switch (filter) {
      _NodesFilter.all => (
        'No nodes recorded',
        'Add a life-vest node offline or connect to a gateway to see live status cards here.',
      ),
      _NodesFilter.sos => (
        'No active SOS alerts',
        'Current v1 sensor packets do not report SOS status yet.',
      ),
      _NodesFilter.delayed => (
        allCount == 0 ? 'No delayed nodes' : 'All recorded nodes are current',
        allCount == 0
            ? 'Connect a gateway to monitor node contact and GPS freshness.'
            : 'Every recorded node currently has a fresh valid GPS fix.',
      ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.borderBright, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontFamily: 'Barlow Condensed',
              fontWeight: FontWeight.w700,
              fontSize: 20,
              letterSpacing: 0.4,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13.5,
              height: 1.45,
              color: palette.textMuted,
            ),
          ),
          if (filter == _NodesFilter.all) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onAddNode,
              icon: const Icon(Icons.add, size: 17),
              label: const Text('Add node'),
            ),
          ],
        ],
      ),
    );
  }
}

class _TacticalNodeCard extends StatelessWidget {
  const _TacticalNodeCard({
    required this.node,
    required this.now,
    required this.isDemo,
    this.registeredLabel,
  });

  final NodeObservation node;
  final DateTime now;
  final bool isDemo;
  final String? registeredLabel;

  String _formatCoord(double lat, double lon) {
    final ns = lat >= 0 ? 'N' : 'S';
    final ew = lon >= 0 ? 'E' : 'W';
    return '${lat.abs().toStringAsFixed(3)}° $ns, ${lon.abs().toStringAsFixed(3)}° $ew';
  }

  @override
  Widget build(BuildContext context) {
    final palette = AgosPalette.of(context);
    final current = node.hasCurrentFix(now);
    final age = node.ageAt(now);
    final elapsed = age.inSeconds < 60
        ? '${age.inSeconds} sec ago'
        : age.inMinutes < 60
        ? '${age.inMinutes} min ago'
        : '${age.inHours} hr ago';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.borderBright, width: 1.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isDemo
                          ? 'NODE ${node.packet.nodeId} (DEMO)'
                          : 'NODE ${node.packet.nodeId}',
                      style: TextStyle(
                        fontFamily: 'Barlow Condensed',
                        fontWeight: FontWeight.w700,
                        fontSize: 25,
                        letterSpacing: 0.5,
                        color: palette.headerTitle,
                      ),
                    ),
                    if (registeredLabel != null && registeredLabel!.isNotEmpty)
                      Text(
                        registeredLabel!,
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 13,
                          color: palette.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _TacticalStatusBadge(online: current),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _TacticalStatColumn(label: 'LAST HOP', value: elapsed),
              ),
              Expanded(
                child: _TacticalStatColumn(
                  label: 'SIGNAL',
                  value: node.rssiDbm == null ? '—' : '${node.rssiDbm} dBm',
                ),
              ),
              const Expanded(
                child: _TacticalStatColumn(label: 'BATTERY', value: 'N/A'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            current &&
                    node.packet.latitude != null &&
                    node.packet.longitude != null
                ? _formatCoord(node.packet.latitude!, node.packet.longitude!)
                : '${node.fixLabel(now)} · Position unavailable',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w500,
              fontSize: 13.5,
              letterSpacing: 0.6,
              color: palette.textMuted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _TacticalStatusBadge extends StatelessWidget {
  const _TacticalStatusBadge({required this.online});

  final bool online;

  @override
  Widget build(BuildContext context) {
    final palette = AgosPalette.of(context);
    final bgColor = online
        ? (palette.isDark ? const Color(0xFF0E2F2C) : const Color(0xFFE6F7F1))
        : (palette.isDark ? const Color(0xFF2B2312) : const Color(0xFFFFF4DC));
    final borderColor = online
        ? palette.online
        : (palette.isDark ? const Color(0xFFC49228) : palette.warning);
    final fgColor = online ? palette.online : palette.warning;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: 1.1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (online)
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: fgColor, shape: BoxShape.circle),
            )
          else
            Icon(Icons.access_time_rounded, size: 13, color: fgColor),
          const SizedBox(width: 6),
          Text(
            online ? 'ONLINE' : 'DELAYED',
            style: TextStyle(
              fontFamily: 'Barlow Semi Condensed',
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
              letterSpacing: 0.6,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _TacticalStatColumn extends StatelessWidget {
  const _TacticalStatColumn({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = AgosPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Barlow Semi Condensed',
                fontWeight: FontWeight.w500,
                fontSize: 11.5,
                letterSpacing: 0.6,
                color: palette.textLabel,
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'Barlow',
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: palette.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label, required this.icon});
  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = AgosPalette.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: palette.accent, size: 22),
            const SizedBox(height: 10),
            Text(
              value,
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 12,
                color: palette.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NodeCard extends StatelessWidget {
  const _NodeCard({
    required this.node,
    required this.now,
    required this.isDemo,
    this.registeredLabel,
  });
  final NodeObservation node;
  final DateTime now;
  final bool isDemo;
  final String? registeredLabel;

  @override
  Widget build(BuildContext context) {
    final palette = AgosPalette.of(context);
    final current = node.hasCurrentFix(now);
    final age = node.ageAt(now);
    final elapsed = age.inSeconds < 60
        ? '${age.inSeconds}s ago'
        : age.inMinutes < 60
        ? '${age.inMinutes}m ago'
        : '${age.inHours}h ago';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: current
                      ? (palette.isDark
                            ? const Color(0xFF143C38)
                            : const Color(0xFFE5F6F0))
                      : (palette.isDark
                            ? const Color(0xFF2B2518)
                            : const Color(0xFFFFF3DC)),
                  foregroundColor: current ? palette.online : palette.warning,
                  child: Text(
                    node.packet.nodeId,
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        registeredLabel != null && registeredLabel!.isNotEmpty
                            ? 'Node ${node.packet.nodeId} · $registeredLabel'
                            : 'Node ${node.packet.nodeId}',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                          color: palette.textPrimary,
                        ),
                      ),
                      Text(
                        '${isDemo ? 'Simulated reception' : 'Last received'} $elapsed',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 12,
                          color: palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  current ? Icons.gps_fixed : Icons.gps_not_fixed,
                  color: current ? palette.online : palette.warning,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              node.fixLabel(now),
              style: TextStyle(
                fontFamily: 'Barlow',
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              current
                  ? '${node.packet.latitude!.toStringAsFixed(6)}, ${node.packet.longitude!.toStringAsFixed(6)}'
                  : 'Current position unavailable',
              style: TextStyle(fontFamily: 'Barlow', color: palette.textMuted),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 18,
              runSpacing: 6,
              children: [
                Text(
                  'RSSI ${node.rssiDbm == null ? '—' : '${node.rssiDbm} dBm'}',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 12,
                    color: palette.textMuted,
                  ),
                ),
                Text(
                  'SNR ${node.snrDb == null ? '—' : '${node.snrDb!.toStringAsFixed(1)} dB'}',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 12,
                    color: palette.textMuted,
                  ),
                ),
                Text(
                  'Satellites ${node.packet.satellites ?? '—'}',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 12,
                    color: palette.textMuted,
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            Wrap(
              spacing: 16,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Priority not reported',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 12,
                    color: palette.textLabel,
                  ),
                ),
                TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    backgroundColor: palette.surface,
                    isScrollControlled: true,
                    builder: (context) => SafeArea(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Node ${node.packet.nodeId} · packet',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 16),
                            SelectableText(
                              node.packet.raw,
                              style: TextStyle(
                                color: palette.online,
                                fontFamily: 'Barlow',
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Coordinates in the packet are the sender’s last report. GPS age and time since reception determine whether they are still current.',
                              style: TextStyle(color: palette.textMuted),
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),
                  ),
                  child: const Text('View packet'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
