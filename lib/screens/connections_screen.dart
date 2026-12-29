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
    this.onOpenSettings,
    this.embedded = false,
  });

  final VanetController controller;
  final VoidCallback onOpenMap;
  final VoidCallback onOpenAlerts;
  final VoidCallback? onOpenSettings;
  final bool embedded;

  @override
  State<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends State<ConnectionsScreen> {
  final TextEditingController _uidCtrl = TextEditingController();

  static const Color _royalDark = Color(0xFF0B43B8);
  static const Color _royalMid = Color(0xFF145CE0);
  static const Color _royalBright = Color(0xFF1C6AEF);
  static const Color _vividRed = Color(0xFFEE1D23);
  static const Color _skyBgTop = Color(0xFFEAF3FF);
  static const Color _skyBgBottom = Color(0xFFE4EFFC);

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
        final onlineCount = friends
            .where((f) => c.onlineRecordForFriend(f.emailKey) != null)
            .length;

        final content = Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_skyBgTop, Color(0xFFF3F8FF), _skyBgBottom],
            ),
          ),
          child: Stack(
            children: [
              // Subtle city skyline illustration pinned at bottom behind cards
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 150,
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _SkylineFooterPainter(),
                  ),
                ),
              ),
              Column(
                children: [
                  if (!widget.embedded) _buildHeroHeader(context),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 680),
                        child: ListView(
                          padding: EdgeInsets.fromLTRB(
                            14,
                            widget.embedded ? 14 : 12,
                            14,
                            28,
                          ),
                          children: [
                            // 1. Floating Royal-Blue "Your UID" Card
                            _buildYourUidCard(myUid),
                            const SizedBox(height: 12),

                            // 2. Live Sharing Status Bar (Start / Stop)
                            _buildSharingStatusCard(c, friends.length),
                            const SizedBox(height: 12),

                            // 3. Add Friend by 6-Digit UID Card
                            _buildAddFriendCard(c, searched),

                            // 4. Incoming Friend Requests
                            if (incoming.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              _buildSectionTitle(
                                icon: Icons.mark_email_unread_rounded,
                                title:
                                    'Incoming Requests (${incoming.length})',
                              ),
                              const SizedBox(height: 8),
                              ...incoming.map(
                                (req) => _buildIncomingCard(context, c, req),
                              ),
                            ],

                            // 5. Sent Friend Requests
                            if (outgoing.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              _buildSectionTitle(
                                icon: Icons.outgoing_mail,
                                title: 'Sent Requests (${outgoing.length})',
                              ),
                              const SizedBox(height: 8),
                              ...outgoing.map(
                                (req) => _buildOutgoingCard(c, req),
                              ),
                            ],

                            const SizedBox(height: 16),

                            // 6. Friends List Header with Online pill badge
                            Row(
                              children: [
                                Expanded(
                                  child: _buildSectionTitle(
                                    icon: Icons.groups_rounded,
                                    title: 'Friends List (${friends.length})',
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: onlineCount > 0
                                        ? const Color(0xFFDCFCE7)
                                        : const Color(0xFFE2E8F0),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: onlineCount > 0
                                              ? const Color(0xFF16A34A)
                                              : const Color(0xFF64748B),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Online: $onlineCount',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: onlineCount > 0
                                              ? const Color(0xFF166534)
                                              : const Color(0xFF475569),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            if (friends.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF0F172A)
                                          .withValues(alpha: 0.05),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const Text(
                                  'No friends added yet. Search your friend\'s 6-digit UID above and send a friend request. Once accepted, you can share live locations & real road routes.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: VanetColors.textMuted,
                                    height: 1.4,
                                  ),
                                ),
                              )
                            else
                              ...List.generate(
                                friends.length,
                                (i) => _buildFriendCard(
                                  context,
                                  c,
                                  friends[i],
                                  i + 1,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

        if (widget.embedded) {
          return content;
        }

        return Scaffold(
          backgroundColor: _skyBgTop,
          body: content,
        );
      },
    );
  }

  Widget _buildHeroHeader(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    return ClipPath(
      clipper: _CurvedHeaderClipper(),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_royalDark, _royalMid, Color(0xFF0B48BE)],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/friends_hero_bg.jpg',
                fit: BoxFit.cover,
                alignment: Alignment.centerRight,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      _royalDark.withValues(alpha: 0.90),
                      _royalMid.withValues(alpha: 0.48),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.44, 0.78],
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(18, topPad + 16, 10, 28),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.groups_rounded,
                        color: Colors.white,
                        size: 46,
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Friends &\nLive Sharing',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                height: 1.12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                            SizedBox(height: 5),
                            Text(
                              'Stay connected, explore together',
                              style: TextStyle(
                                color: Color(0xFFE0ECFF),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 72),
                      if (widget.onOpenSettings != null)
                        Align(
                          alignment: Alignment.topRight,
                          child: IconButton(
                            onPressed: widget.onOpenSettings,
                            tooltip: 'Settings',
                            icon: const Icon(
                              Icons.settings_rounded,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildYourUidCard(String myUid) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [_royalDark, _royalBright, _royalMid],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _royalDark.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            height: 56,
            child: Stack(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: 0.34),
                        const Color(0xFF38BDF8).withValues(alpha: 0.28),
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.35),
                      width: 1.5,
                    ),
                  ),
                  child: const Icon(
                    Icons.person_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.badge_rounded,
                      size: 13,
                      color: _royalDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Your UID',
                  style: TextStyle(
                    color: Color(0xFFDBEAFE),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    myUid.isEmpty ? '------' : myUid,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.8,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 1,
            height: 36,
            margin: const EdgeInsets.symmetric(horizontal: 10),
            color: Colors.white.withValues(alpha: 0.25),
          ),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              onTap: myUid.isEmpty ? null : () => _copyUid(myUid),
              borderRadius: BorderRadius.circular(18),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.copy_rounded,
                      size: 18,
                      color: _royalDark,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Copy',
                      style: TextStyle(
                        color: Color(0xFF0F2B6B),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSharingStatusCard(VanetController c, int friendCount) {
    final active = c.locationSharingEnabled;
    final sharedCount = c.shareWithAllFriends
        ? friendCount
        : c.sharedFriendCount;
    final title = active
        ? (c.shareWithAllFriends && friendCount == 0
            ? 'Sharing Ready'
            : 'Sharing with $sharedCount ${sharedCount == 1 ? 'Friend' : 'Friends'}')
        : 'Sharing Stopped';
    final subtitle = active
        ? 'Live location is active'
        : 'Tap Start to share live location';

    return Container(
      decoration: BoxDecoration(
        color: active ? const Color(0xFFE7F8EE) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: active ? const Color(0xFFBBEFD0) : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: (active ? const Color(0xFF16A34A) : const Color(0xFF0F172A))
                .withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: active
                  ? const Color(0xFF0FA958)
                  : const Color(0xFF94A3B8),
              shape: BoxShape.circle,
            ),
            child: Icon(
              active ? Icons.location_on_rounded : Icons.location_off_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: active
                        ? const Color(0xFF0F5E34)
                        : const Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: active
                        ? const Color(0xFF1E7043)
                        : const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          _StatusActionPill(
            label: 'Start',
            icon: Icons.play_arrow_rounded,
            bgColor: active
                ? const Color(0xFFDCEBFF)
                : const Color(0xFF0E4FC9),
            fgColor: active ? const Color(0xFF0B43B8) : Colors.white,
            onTap: active ? null : c.startLocationSharing,
          ),
          const SizedBox(width: 6),
          _StatusActionPill(
            label: 'Stop',
            icon: Icons.stop_rounded,
            bgColor: const Color(0xFFFFDFE3),
            fgColor: active ? const Color(0xFFE11D2E) : const Color(0xFFF08D96),
            onTap: active ? c.stopLocationSharing : null,
          ),
        ],
      ),
    );
  }

  Widget _buildAddFriendCard(VanetController c, FriendProfile? searched) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: Color(0xFFE6F0FF),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.person_add_alt_1_rounded,
                  color: _royalMid,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Add Friend by 6-Digit UID',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Enter friend\'s UID to share live location',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF475569),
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
                child: TextField(
                  controller: _uidCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  onSubmitted: (_) => _runSearch(),
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0F172A),
                  ),
                  decoration: InputDecoration(
                    hintText: 'Friend UID',
                    hintStyle: const TextStyle(
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: Color(0xFF475569),
                    ),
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
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: const BorderSide(color: Color(0xFFD5E0EE)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide:
                          const BorderSide(color: _royalMid, width: 1.5),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 46,
                child: ElevatedButton(
                  onPressed: c.isSearchingFriendUid ? null : _runSearch,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _royalDark,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size(92, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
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
                      : const Text(
                          'Search',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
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
            const SizedBox(height: 12),
            _buildSearchResultCard(context, c, searched),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionTitle({
    required IconData icon,
    required String title,
  }) {
    return Row(
      children: [
        Icon(icon, color: _royalMid, size: 25),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
        ),
      ],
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
        color: const Color(0xFFF0F6FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Row(
        children: [
          _buildAvatar(isOnline: false, size: 44),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  found.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                Text(
                  'UID: ${found.friendUid}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF475569),
                    fontWeight: FontWeight.w600,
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
                backgroundColor: _royalDark,
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFBFDBFE)),
        boxShadow: [
          BoxShadow(
            color: _royalMid.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildAvatar(isOnline: true, size: 42),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${req.fromName} • UID: ${req.fromFriendUid}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const Text(
                  'Wants to connect & share location',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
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
              backgroundColor: const Color(0xFF0FA958),
              minimumSize: const Size(74, 36),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Accept'),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, color: _vividRed),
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
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          const Icon(Icons.schedule_rounded, color: _royalMid),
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
                  ),
                ),
                const Text(
                  'Pending friend request',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => c.cancelOutgoingFriendRequest(req.toFriendUid),
            child: const Text(
              'Cancel',
              style: TextStyle(color: _vividRed, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar({required bool isOnline, double size = 62}) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFE2F0FF),
            ),
            child: ClipOval(
              child: Transform.scale(
                scale: 1.18,
                child: Image.asset(
                  'assets/images/friend_avatar.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Icon(
                    Icons.person_rounded,
                    color: _royalMid,
                    size: size * 0.58,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: -1,
            bottom: 2,
            child: Container(
              width: size * 0.28,
              height: size * 0.28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isOnline
                    ? const Color(0xFF16A34A)
                    : const Color(0xFF94A3B8),
                border: Border.all(color: Colors.white, width: 2.2),
              ),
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

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE2ECF8),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildAvatar(isOnline: isOnline, size: 62),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'Options',
                          padding: EdgeInsets.zero,
                          iconSize: 20,
                          constraints: const BoxConstraints(),
                          icon: const Icon(
                            Icons.more_horiz_rounded,
                            color: Color(0xFF94A3B8),
                          ),
                          onSelected: (value) {
                            if (value == 'route' &&
                                isOnline &&
                                onlineRec.peerLocation != null) {
                              c.routeToPeerByEmail(
                                friend.email,
                                label: displayName,
                              );
                              widget.onOpenMap();
                            } else if (value == 'remove') {
                              c.removeFriend(friend.friendUid);
                            }
                          },
                          itemBuilder: (_) => [
                            if (isOnline && onlineRec.peerLocation != null)
                              const PopupMenuItem(
                                value: 'route',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.directions_rounded,
                                      size: 18,
                                      color: Color(0xFF16A34A),
                                    ),
                                    SizedBox(width: 8),
                                    Text('Real road route'),
                                  ],
                                ),
                              ),
                            const PopupMenuItem(
                              value: 'remove',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.person_remove_outlined,
                                    size: 18,
                                    color: _vividRed,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Remove friend',
                                    style: TextStyle(color: _vividRed),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      'UID: ${friend.friendUid}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: isOnline
                                ? const Color(0xFFDCFCE7)
                                : const Color(0xFFEAF7EE),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isOnline
                                    ? Icons.check_circle_rounded
                                    : Icons.check_circle_outline_rounded,
                                size: 13,
                                color: isOnline
                                    ? const Color(0xFF16A34A)
                                    : const Color(0xFF15803D),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isOnline
                                    ? 'Sharing Live • ${onlineRec.peerSpeedKmh} km/h'
                                    : 'Not sharing',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF14532D),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (sharingWithThis)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE4EEFF),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.near_me_rounded,
                                  size: 13,
                                  color: _royalDark,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'You → Sharing',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: _royalDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 60,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                color: const Color(0xFFE2E8F0),
              ),
              InkWell(
                onTap: () {
                  if (isOnline && onlineRec.peerLocation != null) {
                    c.routeToPeerByEmail(friend.email, label: displayName);
                  }
                  widget.onOpenMap();
                },
                borderRadius: BorderRadius.circular(14),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.location_on_rounded,
                        color: _royalMid,
                        size: 28,
                      ),
                      SizedBox(height: 2),
                      Text(
                        'View\non Map',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F2B6B),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 46,
            child: sharingWithThis
                ? FilledButton.icon(
                    onPressed: () =>
                        c.toggleFriendLocationSharing(friend.friendUid),
                    icon: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    label: Text(
                      'Stop Sharing with UID ${friend.friendUid}',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: _vividRed,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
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
                    icon: const Icon(Icons.share_location_rounded, size: 20),
                    label: Text(
                      'Share with UID ${friend.friendUid}',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: _royalDark,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _StatusActionPill extends StatelessWidget {
  const _StatusActionPill({
    required this.label,
    required this.icon,
    required this.bgColor,
    required this.fgColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color bgColor;
  final Color fgColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: fgColor),
              const SizedBox(width: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: fgColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CurvedHeaderClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(0, size.height - 16)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height + 10,
        size.width,
        size.height - 16,
      )
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _SkylineFooterPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()
      ..color = const Color(0xFFBBD7FA).withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;

    // Subtle city blocks across bottom edge
    final buildings = <List<double>>[
      [0.00, 0.52, 0.06],
      [0.05, 0.42, 0.07],
      [0.11, 0.58, 0.06],
      [0.16, 0.34, 0.08],
      [0.23, 0.48, 0.06],
      [0.28, 0.30, 0.07],
      [0.34, 0.50, 0.08],
      [0.41, 0.40, 0.07],
      [0.48, 0.55, 0.08],
      [0.55, 0.46, 0.07],
      [0.62, 0.56, 0.06],
      [0.68, 0.36, 0.08],
      [0.75, 0.46, 0.07],
      [0.81, 0.58, 0.06],
      [0.87, 0.40, 0.07],
      [0.93, 0.32, 0.08],
    ];
    for (final b in buildings) {
      final left = size.width * b[0];
      final top = size.height * b[1];
      final width = size.width * b[2];
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, width, size.height - top),
          const Radius.circular(3),
        ),
        fill,
      );
    }

    // Gentle dashed route curve floating above skyline
    final dashPaint = Paint()
      ..color = const Color(0xFF60A5FA).withValues(alpha: 0.65)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(size.width * 0.52, size.height * 0.36)
      ..quadraticBezierTo(
        size.width * 0.68,
        size.height * 0.14,
        size.width * 0.86,
        size.height * 0.34,
      );

    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final end = (distance + 6).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), dashPaint);
        distance += 12;
      }
    }

    // Subtle decorative map pin above the skyline curve
    final pinX = size.width * 0.54;
    final pinY = size.height * 0.28;
    final pinPaint = Paint()
      ..color = const Color(0xFF60A5FA).withValues(alpha: 0.72)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(pinX, pinY - 12), 11, pinPaint);
    final tail = Path()
      ..moveTo(pinX - 9, pinY - 7)
      ..lineTo(pinX, pinY + 8)
      ..lineTo(pinX + 9, pinY - 7)
      ..close();
    canvas.drawPath(tail, pinPaint);
    canvas.drawCircle(
      Offset(pinX, pinY - 12),
      4.5,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
