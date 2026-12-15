import 'package:flutter/material.dart';

import '../../services/mindaptix_v1_api.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ui/kit.dart';
import 'people_screens.dart' show roleLabel;

const _assetCategories = [
  'LAPTOP',
  'PHONE',
  'MONITOR',
  'KEYBOARD',
  'MOUSE',
  'HEADSET',
  'TABLET',
  'HARD_DISK',
  'WEBCAM',
  'CHAIR',
  'OTHER',
];
const _assetConditions = ['NEW', 'GOOD', 'FAIR', 'POOR'];
const _announcementTypes = ['GENERAL', 'URGENT', 'POLICY', 'EVENT', 'HOLIDAY'];
const _holidayTypes = ['PUBLIC', 'OPTIONAL', 'COMPANY'];

// ═════════════════════════════════════════════════════════════
// Assets
// ═════════════════════════════════════════════════════════════

class AssetsScreen extends StatefulWidget {
  const AssetsScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<AssetsScreen> createState() => _AssetsScreenState();
}

class _AssetsScreenState extends State<AssetsScreen> {
  String _filter = 'ALL';

  List<FieldSpec> _assetFields([Json? a]) => [
    FieldSpec('name', 'Asset name', required: true, initial: a?['name']),
    FieldSpec(
      'category',
      'Category',
      kind: FieldKind.select,
      options: enumOptions(_assetCategories),
      required: true,
      initial: a?['category'],
    ),
    FieldSpec('brand', 'Brand', initial: a?['brand']),
    FieldSpec('model', 'Model', initial: a?['model']),
    FieldSpec('serialNumber', 'Serial number', initial: a?['serialNumber']),
    FieldSpec(
      'purchaseDate',
      'Purchase date',
      kind: FieldKind.date,
      initial: a?['purchaseDate'],
    ),
    FieldSpec(
      'purchasePrice',
      'Purchase price (₹)',
      kind: FieldKind.number,
      initial: a == null ? null : numOf(a['purchasePrice']),
    ),
    FieldSpec(
      'condition',
      'Condition',
      kind: FieldKind.select,
      options: enumOptions(_assetConditions),
      initial: a?['condition'] ?? 'GOOD',
      required: true,
    ),
    FieldSpec(
      'notes',
      'Notes',
      kind: FieldKind.multiline,
      initial: a?['notes'],
    ),
  ];

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => widget.client.getModule('assets', forceRefresh: force),
    builder: (context, data, reload) {
      final assets = listOf(data['assets']);
      final canManage = boolOf(data['canManage']);
      final people = listOf(data['employeeOptions']);
      final visible = _filter == 'ALL'
          ? assets
          : assets.where((a) => str(a['status']) == _filter).toList();
      return PageList(
        children: [
          StatGrid(
            cards: [
              {
                'label': 'Total assets',
                'value': '${numOf(data['totalAssets'])}',
                'detail': '',
              },
              {
                'label': 'Assigned',
                'value': '${numOf(data['assignedCount'])}',
                'detail': '',
              },
              {
                'label': 'Available',
                'value': '${numOf(data['availableCount'])}',
                'detail': '',
              },
              {
                'label': 'Lost or damaged',
                'value': '${numOf(data['lostOrDamagedCount'])}',
                'detail': '',
              },
            ],
          ),
          if (canManage) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                onPressed: () async {
                  final ok = await showActionForm(
                    context,
                    client: widget.client,
                    title: 'Add asset',
                    action: 'asset.add',
                    fields: _assetFields(),
                  );
                  if (ok) reload();
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add asset'),
              ),
            ),
          ],
          const SizedBox(height: 12),
          FilterBar(
            options: const [
              'ALL',
              'AVAILABLE',
              'ASSIGNED',
              'RETURNED',
              'LOST',
              'DAMAGED',
            ],
            selected: _filter,
            onChanged: (v) => setState(() => _filter = v),
          ),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            const EmptyState(
              title: 'No assets',
              icon: Icons.devices_other_rounded,
            ),
          for (final a in visible)
            EntityTile(
              leading: IconBubble(
                _iconFor(str(a['category'])),
                color: AppColors.info,
              ),
              title: str(a['name']),
              subtitle: [
                str(a['brand']),
                str(a['model']),
                str(a['serialNumber']),
              ].where((s) => s.isNotEmpty).join(' · '),
              meta: str(a['assignedToName']).isNotEmpty
                  ? 'With ${str(a['assignedToName'])} since ${fmtDate(a['assignedAt'])}'
                  : labelize(a['condition']),
              status: str(a['status']),
              footer: !canManage
                  ? null
                  : ActionRow(
                      children: [
                        if (str(a['status']) == 'AVAILABLE' ||
                            str(a['status']) == 'RETURNED')
                          SmallButton(
                            label: 'Assign',
                            icon: Icons.person_add_rounded,
                            filled: true,
                            onPressed: () async {
                              final ok = await showActionForm(
                                context,
                                client: widget.client,
                                title: 'Assign ${a['name']}',
                                action: 'asset.assign',
                                hidden: {'assetId': str(a['id'])},
                                fields: [
                                  FieldSpec(
                                    'userId',
                                    'Employee',
                                    kind: FieldKind.select,
                                    required: true,
                                    options: [
                                      for (final p in people)
                                        (str(p['id']), str(p['label'])),
                                    ],
                                  ),
                                ],
                              );
                              if (ok) reload();
                            },
                          ),
                        if (str(a['status']) == 'ASSIGNED')
                          SmallButton(
                            label: 'Return',
                            icon: Icons.assignment_return_rounded,
                            onPressed: () async {
                              final ok = await showActionForm(
                                context,
                                client: widget.client,
                                title: 'Return ${a['name']}',
                                action: 'asset.return',
                                hidden: {'assetId': str(a['id'])},
                                fields: [
                                  FieldSpec(
                                    'newStatus',
                                    'Returned as',
                                    kind: FieldKind.select,
                                    required: true,
                                    initial: 'RETURNED',
                                    options: enumOptions([
                                      'RETURNED',
                                      'AVAILABLE',
                                      'DAMAGED',
                                      'LOST',
                                    ]),
                                  ),
                                  const FieldSpec(
                                    'fineAmount',
                                    'Fine (₹, optional)',
                                    kind: FieldKind.number,
                                  ),
                                  const FieldSpec('fineNote', 'Fine note'),
                                ],
                              );
                              if (ok) reload();
                            },
                          ),
                        SmallButton(
                          label: 'Edit',
                          icon: Icons.edit_rounded,
                          onPressed: () async {
                            final ok = await showActionForm(
                              context,
                              client: widget.client,
                              title: 'Edit asset',
                              action: 'asset.update',
                              hidden: {'assetId': str(a['id'])},
                              fields: _assetFields(a),
                            );
                            if (ok) reload();
                          },
                        ),
                        SmallButton(
                          label: 'Delete',
                          icon: Icons.delete_outline_rounded,
                          color: AppColors.danger,
                          onPressed: () async {
                            if (await runCrmAction(
                              context,
                              widget.client,
                              'asset.delete',
                              {'assetId': str(a['id'])},
                              confirmTitle: 'Delete ${a['name']}?',
                              destructive: true,
                            )) {
                              reload();
                            }
                          },
                        ),
                      ],
                    ),
            ),
        ],
      );
    },
  );

  IconData _iconFor(String category) => switch (category) {
    'LAPTOP' => Icons.laptop_mac_rounded,
    'PHONE' => Icons.smartphone_rounded,
    'MONITOR' => Icons.desktop_windows_rounded,
    'KEYBOARD' => Icons.keyboard_rounded,
    'MOUSE' => Icons.mouse_rounded,
    'HEADSET' => Icons.headset_mic_rounded,
    'TABLET' => Icons.tablet_mac_rounded,
    'HARD_DISK' => Icons.storage_rounded,
    'WEBCAM' => Icons.videocam_rounded,
    'CHAIR' => Icons.chair_rounded,
    _ => Icons.devices_other_rounded,
  };
}

// ═════════════════════════════════════════════════════════════
// Announcements
// ═════════════════════════════════════════════════════════════

class AnnouncementsScreen extends StatelessWidget {
  const AnnouncementsScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => client.getModule('announcements', forceRefresh: force),
    builder: (context, data, reload) {
      final items = listOf(data['announcements'])
        ..sort(
          (a, b) => (boolOf(b['isPinned']) ? 1 : 0).compareTo(
            boolOf(a['isPinned']) ? 1 : 0,
          ),
        );
      final canManage = boolOf(data['canManage']);
      return PageList(
        children: [
          if (canManage)
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                onPressed: () async {
                  final ok = await showActionForm(
                    context,
                    client: client,
                    title: 'New announcement',
                    action: 'announcement.create',
                    submitLabel: 'Publish',
                    fields: [
                      const FieldSpec('title', 'Title', required: true),
                      const FieldSpec(
                        'body',
                        'Message',
                        kind: FieldKind.multiline,
                        required: true,
                      ),
                      FieldSpec(
                        'type',
                        'Type',
                        kind: FieldKind.select,
                        options: enumOptions(_announcementTypes),
                        initial: 'GENERAL',
                        required: true,
                      ),
                      const FieldSpec(
                        'expiresAt',
                        'Show until (optional)',
                        kind: FieldKind.date,
                      ),
                      const FieldSpec(
                        'isPinned',
                        'Pin to top',
                        kind: FieldKind.toggle,
                      ),
                    ],
                  );
                  if (ok) reload();
                },
                icon: const Icon(Icons.campaign_rounded),
                label: const Text('New announcement'),
              ),
            ),
          if (items.isEmpty)
            const EmptyState(
              title: 'No announcements',
              icon: Icons.campaign_rounded,
            ),
          for (final a in items)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (boolOf(a['isPinned']))
                        const Padding(
                          padding: EdgeInsets.only(right: 6),
                          child: Icon(
                            Icons.push_pin_rounded,
                            size: 16,
                            color: AppColors.primary,
                          ),
                        ),
                      Pill(str(a['type'])),
                      const Spacer(),
                      Text(
                        fmtDate(a['createdAt']),
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    str(a['title']),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    str(a['body']),
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '— ${str(a['createdByName'])}',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (canManage) ...[
                    const SizedBox(height: 10),
                    ActionRow(
                      children: [
                        SmallButton(
                          label: boolOf(a['isPinned']) ? 'Unpin' : 'Pin',
                          icon: Icons.push_pin_outlined,
                          onPressed: () async {
                            if (await runCrmAction(
                              context,
                              client,
                              'announcement.pin',
                              {'announcementId': str(a['id'])},
                            ))
                              reload();
                          },
                        ),
                        SmallButton(
                          label: 'Delete',
                          icon: Icons.delete_outline_rounded,
                          color: AppColors.danger,
                          onPressed: () async {
                            if (await runCrmAction(
                              context,
                              client,
                              'announcement.delete',
                              {'announcementId': str(a['id'])},
                              confirmTitle: 'Delete announcement?',
                              destructive: true,
                            )) {
                              reload();
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
        ],
      );
    },
  );
}

// ═════════════════════════════════════════════════════════════
// Holidays
// ═════════════════════════════════════════════════════════════

class HolidaysScreen extends StatelessWidget {
  const HolidaysScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => client.getModule('holidays', forceRefresh: force),
    builder: (context, data, reload) {
      final holidays = listOf(data['holidays'])
        ..sort((a, b) => str(a['date']).compareTo(str(b['date'])));
      final today = todayKey();
      final upcoming = holidays
          .where((h) => str(h['date']).compareTo(today) >= 0)
          .toList();
      final past = holidays
          .where((h) => str(h['date']).compareTo(today) < 0)
          .toList();
      final canManage = const {
        'SUPER_ADMIN',
        'MANAGER',
      }.contains(client.currentUser?.role);
      Widget tile(Json h) => EntityTile(
        leading: _HolidayDate(date: str(h['date'])),
        title: str(h['name']),
        subtitle: str(h['description']),
        status: str(h['type']),
        trailing: canManage && !str(h['id']).startsWith('company-holiday')
            ? IconButton(
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.danger,
                ),
                onPressed: () async {
                  if (await runCrmAction(
                    context,
                    client,
                    'holiday.delete',
                    {'holidayId': str(h['id'])},
                    confirmTitle: 'Remove ${h['name']}?',
                    destructive: true,
                  )) {
                    reload();
                  }
                },
              )
            : null,
      );
      return PageList(
        children: [
          if (upcoming.isNotEmpty)
            HeroHeader(
              eyebrow: 'Next holiday',
              title: str(upcoming.first['name']),
              subtitle:
                  '${fmtDate(upcoming.first['date'])} · ${DateTime.parse(str(upcoming.first['date'])).difference(DateTime.parse(today)).inDays} day(s) to go',
            ),
          if (canManage) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final ok = await showActionForm(
                    context,
                    client: client,
                    title: 'Add holiday',
                    action: 'holiday.add',
                    subtitle: 'Everyone gets a reminder before the day.',
                    fields: [
                      const FieldSpec('name', 'Holiday name', required: true),
                      const FieldSpec(
                        'date',
                        'Date',
                        kind: FieldKind.date,
                        required: true,
                      ),
                      FieldSpec(
                        'type',
                        'Type',
                        kind: FieldKind.select,
                        options: enumOptions(_holidayTypes),
                        initial: 'COMPANY',
                        required: true,
                      ),
                      const FieldSpec('description', 'Description'),
                    ],
                  );
                  if (ok) reload();
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add holiday'),
              ),
            ),
          ],
          SectionTitle('Upcoming', count: upcoming.length),
          if (upcoming.isEmpty)
            const EmptyState(
              title: 'No upcoming holidays',
              icon: Icons.celebration_rounded,
            ),
          for (final h in upcoming) tile(h),
          if (past.isNotEmpty) ...[
            SectionTitle('Earlier this year', count: past.length),
            for (final h in past.reversed)
              Opacity(opacity: 0.6, child: tile(h)),
          ],
        ],
      );
    },
  );
}

class _HolidayDate extends StatelessWidget {
  const _HolidayDate({required this.date});
  final String date;

  @override
  Widget build(BuildContext context) {
    final d = DateTime.tryParse(date);
    const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return Container(
      width: 50,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            d == null ? '' : days[d.weekday - 1],
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
          Text(
            d == null ? '--' : '${d.day}',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
          Text(
            d == null ? '' : months[d.month - 1],
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════
// All employee documents (leadership)
// ═════════════════════════════════════════════════════════════

class AllDocumentsScreen extends StatefulWidget {
  const AllDocumentsScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<AllDocumentsScreen> createState() => _AllDocumentsScreenState();
}

class _AllDocumentsScreenState extends State<AllDocumentsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => widget.client.getModule('alldocs', forceRefresh: force),
    builder: (context, data, reload) {
      final groups = listOf(data['groups']);
      final docs = listOf(data['documents']);
      final q = _query.toLowerCase();
      return PageList(
        children: [
          SearchInput(
            hint: 'Search employee',
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 12),
          if (groups.isNotEmpty)
            for (final g in groups.where(
              (g) =>
                  q.isEmpty ||
                  str(
                    g['employeeName'],
                    str(g['fullName']),
                  ).toLowerCase().contains(q),
            ))
              EntityTile(
                leading: Avatar(str(g['employeeName'], str(g['fullName']))),
                title: str(g['employeeName'], str(g['fullName'])),
                subtitle: '${listOf(g['documents']).length} document(s)',
                meta: [
                  for (final d in listOf(g['documents']))
                    labelize(d['documentType']),
                ].join(', '),
                onTap: () => showDetailSheet(
                  context,
                  title: str(g['employeeName'], str(g['fullName'])),
                  children: [
                    for (final d in listOf(g['documents'])) _docTile(d),
                    if (listOf(g['documents']).isEmpty)
                      const EmptyState(title: 'No documents uploaded'),
                  ],
                ),
              )
          else ...[
            if (docs.isEmpty)
              const EmptyState(
                title: 'No documents',
                icon: Icons.folder_open_rounded,
              ),
            for (final d in docs.where(
              (d) =>
                  q.isEmpty || str(d['employeeName']).toLowerCase().contains(q),
            ))
              _docTile(d),
          ],
        ],
      );
    },
  );

  Widget _docTile(Json d) => EntityTile(
    leading: const IconBubble(Icons.description_rounded, size: 36),
    title: labelize(d['documentType']),
    subtitle: [
      str(d['employeeName']),
      str(d['fileName']),
    ].where((s) => s.isNotEmpty).join(' · '),
    meta: [
      'Uploaded ${fmtDate(d['uploadedAt'])}',
      if (str(d['expiryDate']).isNotEmpty)
        'Expires ${fmtDate(d['expiryDate'])}',
    ].join(' · '),
  );
}

// ═════════════════════════════════════════════════════════════
// AI attendance (leadership)
// ═════════════════════════════════════════════════════════════

class AiAttendanceScreen extends StatelessWidget {
  const AiAttendanceScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => client.getModule('ai-attendance', forceRefresh: force),
    builder: (context, data, reload) {
      final occupancy = mapOf(data['occupancy']);
      final attendance = mapOf(data['attendance']);
      final connected = boolOf(occupancy['connected']);
      return PageList(
        children: [
          HeroHeader(
            eyebrow: 'AI attendance',
            title: connected
                ? '${numOf(occupancy['personCount'])} people in office'
                : 'Camera offline',
            subtitle: connected
                ? '${numOf(occupancy['occupiedDesks'])} of ${numOf(occupancy['totalDesks'])} desks occupied · updated ${fmtTime(occupancy['updatedAt'])}'
                : 'The office camera service has not reported recently.',
            trailing: Icon(
              connected ? Icons.videocam_rounded : Icons.videocam_off_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SectionTitle('Today'),
          StatGrid(cards: listOf(attendance['summaryCards'])),
          SectionTitle(
            'Checked in',
            count: listOf(attendance['todayRecords']).length,
          ),
          for (final r in listOf(attendance['todayRecords']))
            EntityTile(
              leading: Avatar(
                str(r['employeeName']),
                imageUrl: str(r['profilePhotoUrl']),
              ),
              title: str(r['employeeName']),
              subtitle:
                  'In ${fmtTime(r['checkInAt'])} · ${labelize(r['workMode'])}',
              status: boolOf(r['isLate']) ? 'LATE' : str(r['status']),
            ),
        ],
      );
    },
  );
}

// ═════════════════════════════════════════════════════════════
// Settings & profile
// ═════════════════════════════════════════════════════════════

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    required this.client,
    required this.onLogout,
    super.key,
  });
  final MindaptixV1ApiClient client;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => client.getModule('settings', forceRefresh: force),
    builder: (context, data, reload) {
      final name = str(
        data['currentUserName'],
        str(client.currentUser?.fullName),
      );
      final role = str(
        data['currentUserRoleLabel'],
        roleLabel(str(client.currentUser?.role)),
      );
      return PageList(
        children: [
          Panel(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Avatar(
                  name,
                  size: 64,
                  imageUrl: str(data['currentUserProfilePhotoUrl']),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        str(data['currentUserEmail']),
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        children: [
                          Pill(role, status: 'INFO'),
                          if (str(data['currentUserDesignation']).isNotEmpty)
                            Pill(
                              str(data['currentUserDesignation']),
                              status: 'x',
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SectionTitle('My account'),
          _SettingsGroup(
            children: [
              _SettingsRow(
                icon: Icons.person_rounded,
                title: 'Profile details',
                subtitle: 'Name, phone, address, emergency contact',
                onTap: () async {
                  final ok = await showActionForm(
                    context,
                    client: client,
                    title: 'Profile details',
                    action: 'account.profile',
                    fields: [
                      FieldSpec(
                        'fullName',
                        'Full name',
                        required: true,
                        initial: data['currentUserName'],
                      ),
                      FieldSpec(
                        'email',
                        'Email',
                        kind: FieldKind.email,
                        required: true,
                        initial: data['currentUserEmail'],
                      ),
                      FieldSpec(
                        'phone',
                        'Phone',
                        kind: FieldKind.phone,
                        initial: data['currentUserPhone'],
                      ),
                      FieldSpec(
                        'designation',
                        'Designation',
                        initial: data['currentUserDesignation'],
                      ),
                      FieldSpec(
                        'department',
                        'Department',
                        initial: data['currentUserDepartment'],
                      ),
                      FieldSpec(
                        'dateOfBirth',
                        'Date of birth',
                        kind: FieldKind.date,
                        initial: data['currentUserDateOfBirth'],
                      ),
                      FieldSpec(
                        'address',
                        'Address',
                        kind: FieldKind.multiline,
                        initial: data['currentUserAddress'],
                      ),
                      FieldSpec(
                        'emergencyContact',
                        'Emergency contact',
                        initial: data['currentUserEmergencyContact'],
                      ),
                    ],
                  );
                  if (ok) reload();
                },
              ),
              _SettingsRow(
                icon: Icons.photo_camera_rounded,
                title: 'Profile photo',
                subtitle: 'Shown across the CRM',
                onTap: () async {
                  final ok = await showActionForm(
                    context,
                    client: client,
                    title: 'Profile photo',
                    action: 'account.photo',
                    submitLabel: 'Upload',
                    fields: const [
                      FieldSpec(
                        'profilePhoto',
                        'Choose a photo',
                        kind: FieldKind.file,
                        required: true,
                      ),
                    ],
                  );
                  if (ok) reload();
                },
              ),
              _SettingsRow(
                icon: Icons.lock_rounded,
                title: 'Change password',
                subtitle: 'Use 8+ characters with a symbol',
                onTap: () {
                  showActionForm(
                    context,
                    client: client,
                    title: 'Change password',
                    action: 'account.password',
                    submitLabel: 'Update password',
                    fields: const [
                      FieldSpec(
                        'currentPassword',
                        'Current password',
                        kind: FieldKind.password,
                        required: true,
                      ),
                      FieldSpec(
                        'newPassword',
                        'New password',
                        kind: FieldKind.password,
                        required: true,
                      ),
                      FieldSpec(
                        'confirmPassword',
                        'Confirm new password',
                        kind: FieldKind.password,
                        required: true,
                      ),
                    ],
                  );
                },
              ),
              _SettingsRow(
                icon: Icons.account_balance_rounded,
                title: 'Bank details',
                subtitle: boolOf(data['bankDetailsSaved'])
                    ? '${str(data['currentUserBankName'])} · saved'
                    : 'Needed for salary transfer',
                onTap: () async {
                  final ok = await showActionForm(
                    context,
                    client: client,
                    title: 'Bank details',
                    action: 'account.bank',
                    fields: [
                      FieldSpec(
                        'bankName',
                        'Bank name',
                        required: true,
                        initial: data['currentUserBankName'],
                      ),
                      FieldSpec(
                        'bankAccountNumber',
                        'Account number',
                        required: true,
                        initial: data['currentUserBankAccountNumber'],
                      ),
                      FieldSpec(
                        'bankIfscCode',
                        'IFSC code',
                        required: true,
                        initial: data['currentUserBankIfscCode'],
                      ),
                      FieldSpec(
                        'panNumber',
                        'PAN',
                        initial: data['currentUserPanNumber'],
                      ),
                    ],
                  );
                  if (ok) reload();
                },
              ),
            ],
          ),
          if (boolOf(data['canManageCompany'])) ...[
            const SectionTitle('Company'),
            _SettingsGroup(
              children: [
                _SettingsRow(
                  icon: Icons.business_rounded,
                  title: str(data['companyName'], 'Company settings'),
                  subtitle:
                      'Hours ${str(data['workStart'])}–${str(data['workEnd'])} · Grace ${numOf(data['lateGraceMinutes'])} min',
                  onTap: () async {
                    final ok = await showActionForm(
                      context,
                      client: client,
                      title: 'Company settings',
                      action: 'settings.company',
                      fields: [
                        FieldSpec(
                          'companyName',
                          'Company name',
                          required: true,
                          initial: data['companyName'],
                        ),
                        FieldSpec(
                          'workStart',
                          'Work starts',
                          kind: FieldKind.time,
                          required: true,
                          initial: data['workStart'],
                        ),
                        FieldSpec(
                          'workEnd',
                          'Work ends',
                          kind: FieldKind.time,
                          required: true,
                          initial: data['workEnd'],
                        ),
                        FieldSpec(
                          'lateGraceMinutes',
                          'Late grace (minutes)',
                          kind: FieldKind.number,
                          initial: data['lateGraceMinutes'],
                        ),
                        FieldSpec(
                          'workingDays',
                          'Working days / month',
                          kind: FieldKind.number,
                          initial: data['workingDays'],
                        ),
                        FieldSpec(
                          'salaryDay',
                          'Salary day',
                          kind: FieldKind.number,
                          initial: data['salaryDay'],
                        ),
                        FieldSpec(
                          'leavePolicy',
                          'Leave policy',
                          kind: FieldKind.multiline,
                          initial: data['leavePolicy'],
                        ),
                        FieldSpec(
                          'officeName',
                          'Office name',
                          initial: data['officeName'],
                        ),
                        FieldSpec(
                          'officeAddress',
                          'Office address',
                          kind: FieldKind.multiline,
                          initial: data['officeAddress'],
                        ),
                        FieldSpec(
                          'officeLatitude',
                          'Office latitude',
                          kind: FieldKind.number,
                          initial: data['officeLatitude'],
                        ),
                        FieldSpec(
                          'officeLongitude',
                          'Office longitude',
                          kind: FieldKind.number,
                          initial: data['officeLongitude'],
                        ),
                        FieldSpec(
                          'geoFenceRadiusMeters',
                          'Geo-fence radius (m)',
                          kind: FieldKind.number,
                          initial: data['geoFenceRadiusMeters'],
                        ),
                        FieldSpec(
                          'geoFenceEnabled',
                          'Geo-fence check-in',
                          kind: FieldKind.toggle,
                          initial: data['geoFenceEnabled'],
                        ),
                      ],
                    );
                    if (ok) reload();
                  },
                ),
              ],
            ),
          ],
          const SectionTitle('Work policy'),
          Panel(
            child: Column(
              children: [
                KeyValue(
                  'Office hours',
                  '${str(data['workStart'])} – ${str(data['workEnd'])}',
                ),
                KeyValue('Office', str(data['officeName'])),
                KeyValue('Leave policy', str(data['leavePolicy'])),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: const BorderSide(color: AppColors.dangerLight),
              ),
              onPressed: () async {
                if (await confirmDialog(
                  context,
                  title: 'Log out?',
                  message: 'You will need to sign in again.',
                  confirmLabel: 'Log out',
                )) {
                  onLogout();
                }
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Log out'),
            ),
          ),
        ],
      );
    },
  );
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          children[i],
          if (i < children.length - 1) const Divider(indent: 64, height: 1),
        ],
      ],
    ),
  );
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    leading: IconBubble(icon, size: 38),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(subtitle, style: const TextStyle(fontSize: 12.5)),
    trailing: const Icon(
      Icons.chevron_right_rounded,
      color: AppColors.textMuted,
    ),
  );
}
