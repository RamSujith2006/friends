import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/firebase_sync_service.dart';
import '../state/vanet_controller.dart';
import '../theme/vanet_theme.dart';

class ConnectionsScreen extends StatefulWidget {
  const ConnectionsScreen({
    super.key,
    required this.controller,
    required this.onOpenMap,
    required this.onOpenAlerts,
    this.embedded = false,
  });

  final VanetController controller;
  final VoidCallback onOpenMap;
  final VoidCallback onOpenAlerts;
  final bool embedded;

  @override
  State<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends State<ConnectionsScreen> {
  final TextEditingController _uidCtrl = TextEditingController();

  @override
  void dispose() {
    _uidCtrl.dispose();
    super.dispose();
  }

  Future<void> _copyUid(String uid) async {
    if (uid.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: uid));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied your UID: $uid'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _runSearch() async {
    FocusScope.of(context).unfocus();
    await widget.controller.searchFriendByUid(_uidCtrl.text);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final myUid = c.myFriendUid;
        final friends = c.friends;
        final incoming = c.incomingFriendRequests;
        final outgoing = c.outgoingFriendRequests;
        final searched = c.searchedFriend;

        final body = ListView(
          padding: const EdgeInsets.all(14),
          children: [
            // 1. Your Unique 6-Digit Friend UID Card
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0E3A75), Color(0xFF1363DF)],
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.badge_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Your Unique Friend UID',
                          style: TextStyle(
                            color: Color(0xFFDBEAFE),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          myUid.isEmpty ? '------' : myUid,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 3.0,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: myUid.isEmpty ? null : () => _copyUid(myUid),
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('Copy'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: VanetColors.navyBar,
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // 2. Start / Stop Live Location Sharing to ALL Friends at once
            Container(
              decoration: BoxDecoration(
                color: c.locationSharingEnabled
                    ? const Color(0xFFECFDF5)
                    : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: c.locationSharingEnabled
                      ? VanetColors.successGreen
                      : VanetColors.border,
                  width: c.locationSharingEnabled ? 1.5 : 1.0,
                ),
              ),
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: (c.locationSharingEnabled
                                  ? VanetColors.successGreen
                                  : VanetColors.textMuted)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          c.locationSharingEnabled
                              ? Icons.share_location_rounded
                              : Icons.location_off_rounded,
                          color: c.locationSharingEnabled
                              ? VanetColors.successGreen
                              : VanetColors.textMuted,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.shareWithAllFriends
                                  ? 'Sharing Live to All Friends'
                                  : (c.locationSharingEnabled
                                      ? 'Sharing with ${c.sharedFriendCount} Selected Friend(s)'
                                      : 'Location Sharing Stopped'),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: c.locationSharingEnabled
                                    ? VanetColors.successGreen
                                    : VanetColors.textDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              c.shareWithAllFriends
                                  ? 'All ${friends.length} friend(s) can see your live location right now.'
                                  : (c.locationSharingEnabled
                                      ? 'Only the selected friend(s) below can see you.'
                                      : 'Tap Start All to share with everyone, or Share on a single friend below.'),
                              style: const TextStyle(
                                fontSize: 12,
                                color: VanetColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: c.locationSharingEnabled
                              ? null
                              : c.startLocationSharing,
                          icon: const Icon(Icons.play_arrow_rounded, size: 20),
                          label: const Text('Start Sharing'),
                          style: FilledButton.styleFrom(
                            backgroundColor: VanetColors.successGreen,
                            minimumSize: const Size(0, 42),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: c.locationSharingEnabled
                              ? c.stopLocationSharing
                              : null,
                          icon: const Icon(Icons.stop_rounded, size: 20),
                          label: const Text('Stop Sharing'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: VanetColors.alertRed,
                            side: BorderSide(
                              color: c.locationSharingEnabled
                                  ? VanetColors.alertRed
                                  : VanetColors.border,
                            ),
                            minimumSize: const Size(0, 42),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // 3. Search Friend by 6-Digit UID Card
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: VanetColors.border),
              ),
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Add Friend by 6-Digit UID',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: VanetColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Share your 6-digit UID or search a friend\'s UID to send a friend request & share live location.',
                    style: TextStyle(
                      fontSize: 12,
                      color: VanetColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _uidCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          onSubmitted: (_) => _runSearch(),
                          decoration: InputDecoration(
                            hintText: 'Enter 6-digit UID (e.g. 482917)',
                            labelText: 'Friend UID',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _uidCtrl.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close_rounded, size: 18),
                                    onPressed: () {
                                      _uidCtrl.clear();
                                      c.clearFriendSearch();
                                      setState(() {});
                                    },
                                  )
                                : null,
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton(
                          onPressed: c.isSearchingFriendUid ? null : _runSearch,
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(86, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          child: c.isSearchingFriendUid
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Search'),
                        ),
                      ),
                    ],
                  ),
                  if (c.friendSearchMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      c.friendSearchMessage!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: VanetColors.warningOrange,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (searched != null) ...[
                    const SizedBox(height: 10),
                    _buildSearchResultCard(context, c, searched),
                  ],
                ],
              ),
            ),

            // 3. Incoming Friend Requests
            if (incoming.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'Incoming Friend Requests (${incoming.length})',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: VanetColors.textDark,
                ),
              ),
              const SizedBox(height: 8),
              ...incoming.map((req) => _buildIncomingCard(context, c, req)),
            ],

            // 4. Sent Friend Requests
            if (outgoing.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'Sent Requests (${outgoing.length})',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: VanetColors.textDark,
                ),
              ),
              const SizedBox(height: 8),
              ...outgoing.map((req) => _buildOutgoingCard(c, req)),
            ],

            const SizedBox(height: 14),

            // 5. All Friends List
            Text(
              'Friends List (${friends.length})',
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: VanetColors.textDark,
              ),
            ),
            const SizedBox(height: 8),
            if (friends.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: VanetColors.border),
                ),
                child: const Text(
                  'No friends added yet. Search your friend\'s 6-digit UID above and send a friend request. Once accepted, you can see each other\'s live location & real road route.',
                  style: TextStyle(
                    fontSize: 13,
                    color: VanetColors.textMuted,
                    height: 1.35,
                  ),
                ),
              )
            else
              ...List.generate(
                friends.length,
                (i) => _buildFriendCard(context, c, friends[i], i + 1),
              ),
          ],
        );

        if (widget.embedded) {
          return body;
        }

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: const Row(
              children: [
                Icon(Icons.people_rounded, size: 22),
                SizedBox(width: 10),
                Text('Friends & Live Sharing'),
              ],
            ),
          ),
          body: body,
        );
      },
    );
  }

  Widget _buildSearchResultCard(
    BuildContext context,
    VanetController c,
    FriendProfile found,
  ) {
    final isFriend = c.isAlreadyFriend(found.friendUid);
    final isPending = c.hasOutgoingRequestTo(found.friendUid);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: VanetColors.highlightCardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: VanetColors.softBlueBg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(
              Icons.directions_car_filled_rounded,
              color: VanetColors.primaryBlue,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  found.name,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: VanetColors.navyBar,
                  ),
                ),
                Text(
                  'UID: ${found.friendUid}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: VanetColors.textMuted,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
          if (isFriend)
            const Chip(
              label: Text('Friends'),
              backgroundColor: VanetColors.successGreenSoft,
              labelStyle: TextStyle(
                color: VanetColors.successGreen,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            )
          else if (isPending)
            const Chip(
              label: Text('Requested'),
              backgroundColor: VanetColors.softBlueBg,
              labelStyle: TextStyle(
                color: VanetColors.primaryBlue,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            )
          else
            FilledButton.icon(
              onPressed: () async {
                await c.sendFriendRequestTo(found);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Friend request sent to UID ${found.friendUid}',
                    ),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
              label: const Text('Add Friend'),
              style: FilledButton.styleFrom(
                backgroundColor: VanetColors.primaryBlue,
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildIncomingCard(
    BuildContext context,
    VanetController c,
    FriendRequestRecord req,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: VanetColors.highlightCardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: VanetColors.softBlueBg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(
              Icons.person_add_rounded,
              color: VanetColors.primaryBlue,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${req.fromName} • UID: ${req.fromFriendUid}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: VanetColors.textDark,
                  ),
                ),
                const Text(
                  'Wants to connect & share location',
                  style: TextStyle(fontSize: 12, color: VanetColors.textMuted),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: () async {
              await c.respondToFriendRequest(req, accept: true);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('UID ${req.fromFriendUid} added to Friends!'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            style: FilledButton.styleFrom(
              backgroundColor: VanetColors.successGreen,
              minimumSize: const Size(74, 36),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: const Text('Accept'),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.close_rounded, color: VanetColors.alertRed),
            tooltip: 'Decline',
            onPressed: () => c.respondToFriendRequest(req, accept: false),
          ),
        ],
      ),
    );
  }

  Widget _buildOutgoingCard(VanetController c, FriendRequestRecord req) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: VanetColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.schedule_rounded, color: VanetColors.primaryBlue),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'UID: ${req.toFriendUid}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    fontFamily: 'monospace',
                  ),
                ),
                const Text(
                  'Pending friend request',
                  style: TextStyle(fontSize: 12, color: VanetColors.textMuted),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => c.cancelOutgoingFriendRequest(req.toFriendUid),
            child: const Text(
              'Cancel',
              style: TextStyle(color: VanetColors.alertRed),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFriendCard(
    BuildContext context,
    VanetController c,
    FriendProfile friend,
    int vehicleNumber,
  ) {
    final onlineRec = c.onlineRecordForFriend(friend.emailKey);
    final isOnline = onlineRec != null;
    final sharingWithThis = c.isSharingWithFriend(friend.friendUid);
    final displayName = (isOnline && onlineRec.peerName.trim().isNotEmpty)
        ? onlineRec.peerName.trim()
        : (friend.name.trim().isNotEmpty
            ? friend.name.trim()
            : 'Vehicle $vehicleNumber');
    final accent = isOnline ? VanetColors.successGreen : VanetColors.textMuted;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: sharingWithThis ? const Color(0xFFF0FDF4) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (isOnline || sharingWithThis)
              ? VanetColors.successGreen.withValues(alpha: 0.45)
              : VanetColors.border,
        ),
      ),
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.directions_car_filled_rounded,
                  color: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$displayName  •  UID: ${friend.friendUid}',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: VanetColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            isOnline
                                ? 'Sharing Live • ${onlineRec.peerSpeedKmh} km/h'
                                : 'Not sharing',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                        if (sharingWithThis)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: VanetColors.softBlueBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'You → Sharing',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: VanetColors.primaryBlue,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (isOnline && onlineRec.peerLocation != null)
                IconButton(
                  icon: const Icon(
                    Icons.directions_rounded,
                    color: VanetColors.successGreen,
                  ),
                  tooltip: 'Real road route',
                  onPressed: () {
                    c.routeToPeerByEmail(
                      friend.email,
                      label: displayName,
                    );
                    widget.onOpenMap();
                  },
                ),
              if (isOnline)
                IconButton(
                  icon: const Icon(
                    Icons.map_outlined,
                    color: VanetColors.primaryBlue,
                  ),
                  tooltip: 'See on map',
                  onPressed: widget.onOpenMap,
                ),
              IconButton(
                icon: const Icon(
                  Icons.person_remove_outlined,
                  color: VanetColors.alertRed,
                  size: 20,
                ),
                tooltip: 'Remove friend',
                onPressed: () => c.removeFriend(friend.friendUid),
              ),
            ],
          ),
          const SizedBox(height: 10),
          sharingWithThis
              ? OutlinedButton.icon(
                  onPressed: () =>
                      c.toggleFriendLocationSharing(friend.friendUid),
                  icon: const Icon(Icons.stop_rounded, size: 17),
                  label: Text('Stop Sharing with UID ${friend.friendUid}'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: VanetColors.alertRed,
                    side: const BorderSide(color: VanetColors.alertRed),
                    minimumSize: const Size(double.infinity, 38),
                  ),
                )
              : FilledButton.icon(
                  onPressed: () {
                    c.toggleFriendLocationSharing(friend.friendUid);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Now sharing your live location with UID ${friend.friendUid}',
                        ),
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  icon: const Icon(Icons.share_location_rounded, size: 17),
                  label: Text('Share Location with UID ${friend.friendUid}'),
                  style: FilledButton.styleFrom(
                    backgroundColor: VanetColors.primaryBlue,
                    minimumSize: const Size(double.infinity, 38),
                  ),
                ),
        ],
      ),
    );
  }
}
