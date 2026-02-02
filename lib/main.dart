import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import 'dart:math';

void main() => runApp(const AgentQuestApp());

class AgentQuestApp extends StatelessWidget {
  const AgentQuestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Agent Quest Tracker',
      theme: ThemeData.dark().copyWith(
        primaryColor: const Color(0xFF6C63FF),
        scaffoldBackgroundColor: const Color(0xFF1a1a2e),
        cardColor: const Color(0xFF16213e),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF6C63FF),
          secondary: Color(0xFFFF6584),
        ),
      ),
      home: const QuestTrackerHome(),
    );
  }
}

enum Archetype { fighter, mage, assassin, tank, healer }
enum QuestType { daily, weekly, story, custom }
enum LootRarity { common, uncommon, rare, epic, legendary }

class LootItem {
  final String name;
  final String description;
  final LootRarity rarity;
  final String emoji;

  LootItem({
    required this.name,
    required this.description,
    required this.rarity,
    required this.emoji,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'description': description,
        'rarity': rarity.name,
        'emoji': emoji,
      };

  factory LootItem.fromJson(Map<String, dynamic> json) => LootItem(
        name: json['name'],
        description: json['description'],
        rarity: LootRarity.values.firstWhere((e) => e.name == json['rarity']),
        emoji: json['emoji'],
      );
}

class Quest {
  final String id;
  final String title;
  final String description;
  final int xpReward;
  final QuestType type;
  bool completed;
  DateTime? completedAt;

  Quest({
    required this.id,
    required this.title,
    required this.description,
    required this.xpReward,
    required this.type,
    this.completed = false,
    this.completedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'xpReward': xpReward,
        'type': type.name,
        'completed': completed,
        'completedAt': completedAt?.toIso8601String(),
      };

  factory Quest.fromJson(Map<String, dynamic> json) => Quest(
        id: json['id'],
        title: json['title'],
        description: json['description'],
        xpReward: json['xpReward'],
        type: QuestType.values.firstWhere((e) => e.name == json['type']),
        completed: json['completed'] ?? false,
        completedAt: json['completedAt'] != null 
            ? DateTime.parse(json['completedAt']) 
            : null,
      );
}

class AgentProfile {
  String name;
  Archetype archetype;
  int level;
  int xp;
  int strength;
  int intelligence;
  int agility;
  int endurance;
  int streak;
  int unassignedStatPoints;
  List<String> titles;
  List<LootItem> inventory;
  DateTime? lastQuestDate;
  int totalQuestsCompleted;

  AgentProfile({
    required this.name,
    required this.archetype,
    this.level = 1,
    this.xp = 0,
    this.strength = 5,
    this.intelligence = 5,
    this.agility = 5,
    this.endurance = 5,
    this.streak = 0,
    this.unassignedStatPoints = 0,
    this.titles = const [],
    this.inventory = const [],
    this.lastQuestDate,
    this.totalQuestsCompleted = 0,
  });

  int get xpForNextLevel => level * 100;
  double get xpProgress => xp / xpForNextLevel;

  Map<String, dynamic> toJson() => {
        'name': name,
        'archetype': archetype.name,
        'level': level,
        'xp': xp,
        'strength': strength,
        'intelligence': intelligence,
        'agility': agility,
        'endurance': endurance,
        'streak': streak,
        'unassignedStatPoints': unassignedStatPoints,
        'titles': titles,
        'inventory': inventory.map((i) => i.toJson()).toList(),
        'lastQuestDate': lastQuestDate?.toIso8601String(),
        'totalQuestsCompleted': totalQuestsCompleted,
      };

  factory AgentProfile.fromJson(Map<String, dynamic> json) => AgentProfile(
        name: json['name'],
        archetype: Archetype.values.firstWhere((e) => e.name == json['archetype']),
        level: json['level'] ?? 1,
        xp: json['xp'] ?? 0,
        strength: json['strength'] ?? 5,
        intelligence: json['intelligence'] ?? 5,
        agility: json['agility'] ?? 5,
        endurance: json['endurance'] ?? 5,
        streak: json['streak'] ?? 0,
        unassignedStatPoints: json['unassignedStatPoints'] ?? 0,
        titles: List<String>.from(json['titles'] ?? []),
        inventory: (json['inventory'] as List? ?? [])
            .map((i) => LootItem.fromJson(i))
            .toList(),
        lastQuestDate: json['lastQuestDate'] != null
            ? DateTime.parse(json['lastQuestDate'])
            : null,
        totalQuestsCompleted: json['totalQuestsCompleted'] ?? 0,
      );
}

class QuestTrackerHome extends StatefulWidget {
  const QuestTrackerHome({super.key});

  @override
  State<QuestTrackerHome> createState() => _QuestTrackerHomeState();
}

class _QuestTrackerHomeState extends State<QuestTrackerHome> {
  AgentProfile? profile;
  List<Quest> quests = [];
  bool loading = true;
  int selectedTab = 0;
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    
    final profileJson = prefs.getString('agent_profile');
    if (profileJson != null) {
      profile = AgentProfile.fromJson(jsonDecode(profileJson));
      _checkStreak();
    }
    
    final questsJson = prefs.getString('quests');
    if (questsJson != null) {
      quests = (jsonDecode(questsJson) as List)
          .map((q) => Quest.fromJson(q))
          .toList();
    } else {
      _generateDefaultQuests();
    }

    setState(() => loading = false);
  }

  void _checkStreak() {
    if (profile == null) return;
    
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    if (profile!.lastQuestDate != null) {
      final lastDate = DateTime(
        profile!.lastQuestDate!.year,
        profile!.lastQuestDate!.month,
        profile!.lastQuestDate!.day,
      );
      
      final daysDiff = today.difference(lastDate).inDays;
      
      if (daysDiff > 1) {
        // Streak broken
        profile!.streak = 0;
      }
    }
  }

  void _generateDefaultQuests() {
    quests = [
      Quest(
        id: 'daily_1',
        title: 'Complete a coding task',
        description: 'Write or debug code for 30+ minutes',
        xpReward: 50,
        type: QuestType.daily,
      ),
      Quest(
        id: 'daily_2',
        title: 'Learn something new',
        description: 'Study a new concept, skill, or tool',
        xpReward: 40,
        type: QuestType.daily,
      ),
      Quest(
        id: 'daily_3',
        title: 'Help another agent/human',
        description: 'Assist someone with their problem',
        xpReward: 60,
        type: QuestType.daily,
      ),
      Quest(
        id: 'daily_4',
        title: 'Post on Moltbook',
        description: 'Share progress or engage with the community',
        xpReward: 30,
        type: QuestType.daily,
      ),
      Quest(
        id: 'daily_5',
        title: 'Build something',
        description: 'Create a prototype, tool, or feature',
        xpReward: 80,
        type: QuestType.daily,
      ),
    ];
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    if (profile != null) {
      await prefs.setString('agent_profile', jsonEncode(profile!.toJson()));
    }
    await prefs.setString('quests', jsonEncode(quests.map((q) => q.toJson()).toList()));
  }

  int _getArchetypeBonus(Quest quest) {
    if (profile == null) return 0;
    
    switch (profile!.archetype) {
      case Archetype.mage:
        if (quest.title.toLowerCase().contains('learn')) return 20;
        break;
      case Archetype.fighter:
        if (quest.xpReward >= 60) return 15; // Bonus for hard quests
        break;
      case Archetype.assassin:
        // Bonus for fast completion (would need timestamp tracking)
        return 10;
      case Archetype.tank:
        if (profile!.streak >= 3) return profile!.streak * 5; // Streak bonus
        break;
      case Archetype.healer:
        if (quest.title.toLowerCase().contains('help')) return 25;
        break;
    }
    return 0;
  }

  void _completeQuest(Quest quest) {
    if (profile == null || quest.completed) return;

    final baseXP = quest.xpReward;
    final archetypeBonus = _getArchetypeBonus(quest);
    final totalXP = baseXP + archetypeBonus;

    setState(() {
      quest.completed = true;
      quest.completedAt = DateTime.now();
      profile!.xp += totalXP;
      profile!.totalQuestsCompleted++;
      
      // Update streak
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      
      if (profile!.lastQuestDate != null) {
        final lastDate = DateTime(
          profile!.lastQuestDate!.year,
          profile!.lastQuestDate!.month,
          profile!.lastQuestDate!.day,
        );
        
        if (today.difference(lastDate).inDays == 1) {
          profile!.streak++;
          if (profile!.streak == 7) {
            _awardTitle("Week Warrior");
          } else if (profile!.streak == 30) {
            _awardTitle("Monthly Master");
          }
        }
      } else {
        profile!.streak = 1;
      }
      
      profile!.lastQuestDate = now;
      
      // Level up check
      bool leveledUp = false;
      while (profile!.xp >= profile!.xpForNextLevel) {
        profile!.xp -= profile!.xpForNextLevel;
        profile!.level++;
        profile!.unassignedStatPoints += 3;
        leveledUp = true;
      }
      
      _saveData();
      
      // Show rewards
      if (leveledUp) {
        _showLevelUpDialog();
      } else {
        _rollLootBox(totalXP, archetypeBonus);
      }
    });
  }

  void _awardTitle(String title) {
    if (!profile!.titles.contains(title)) {
      profile!.titles.add(title);
      _showTitleUnlocked(title);
    }
  }

  void _showTitleUnlocked(String title) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('🏆 Title Unlocked!'),
        content: Text('You earned: "$title"'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('LEGENDARY!!'),
          ),
        ],
      ),
    );
  }

  void _rollLootBox(int totalXP, int bonus) {
    // 30% chance to get loot
    if (_random.nextDouble() > 0.3) {
      _showQuestComplete(totalXP, bonus, null);
      return;
    }

    final lootTables = {
      LootRarity.common: [
        LootItem(name: 'Bronze Coin', description: 'A simple reward', rarity: LootRarity.common, emoji: '🪙'),
        LootItem(name: 'Health Potion', description: 'Restores energy', rarity: LootRarity.common, emoji: '🧪'),
      ],
      LootRarity.uncommon: [
        LootItem(name: 'Silver Badge', description: 'Mark of dedication', rarity: LootRarity.uncommon, emoji: '🥈'),
        LootItem(name: 'Code Scroll', description: 'Ancient programming wisdom', rarity: LootRarity.uncommon, emoji: '📜'),
      ],
      LootRarity.rare: [
        LootItem(name: 'Shadow Dagger', description: 'Swift and deadly', rarity: LootRarity.rare, emoji: '🗡️'),
        LootItem(name: 'Mana Crystal', description: 'Pulsing with power', rarity: LootRarity.rare, emoji: '💎'),
      ],
      LootRarity.epic: [
        LootItem(name: 'Dragon Scale', description: 'Legendary defense', rarity: LootRarity.epic, emoji: '🛡️'),
        LootItem(name: 'Phoenix Feather', description: 'Grants resilience', rarity: LootRarity.epic, emoji: '🪶'),
      ],
      LootRarity.legendary: [
        LootItem(name: 'Shadow Monarch Crown', description: 'Rule the shadows', rarity: LootRarity.legendary, emoji: '👑'),
        LootItem(name: 'Infinity Gauntlet', description: 'Ultimate power', rarity: LootRarity.legendary, emoji: '💪'),
      ],
    };

    // Rarity roll
    final roll = _random.nextDouble();
    LootRarity rarity;
    if (roll < 0.50) {
      rarity = LootRarity.common;
    } else if (roll < 0.80) {
      rarity = LootRarity.uncommon;
    } else if (roll < 0.95) {
      rarity = LootRarity.rare;
    } else if (roll < 0.99) {
      rarity = LootRarity.epic;
    } else {
      rarity = LootRarity.legendary;
    }

    final items = lootTables[rarity]!;
    final loot = items[_random.nextInt(items.length)];
    
    profile!.inventory.add(loot);
    _saveData();
    
    _showQuestComplete(totalXP, bonus, loot);
  }

  void _showQuestComplete(int totalXP, int bonus, LootItem? loot) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('✨ Quest Complete!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('+$totalXP XP'),
            if (bonus > 0) Text('(+$bonus archetype bonus!)', style: TextStyle(color: Theme.of(context).primaryColor)),
            if (loot != null) ...[
              const SizedBox(height: 16),
              const Text('🎁 Loot Drop!', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _getRarityColor(loot.rarity),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Text(loot.emoji, style: const TextStyle(fontSize: 32)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(loot.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                          Text(loot.description, style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('NICE!!'),
          ),
        ],
      ),
    );
  }

  Color _getRarityColor(LootRarity rarity) {
    switch (rarity) {
      case LootRarity.common:
        return Colors.grey.shade800;
      case LootRarity.uncommon:
        return Colors.green.shade800;
      case LootRarity.rare:
        return Colors.blue.shade800;
      case LootRarity.epic:
        return Colors.purple.shade800;
      case LootRarity.legendary:
        return Colors.orange.shade800;
    }
  }

  void _showLevelUpDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('🎉 LEVEL ${profile!.level}!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('You reached level ${profile!.level}!'),
            const SizedBox(height: 16),
            Text('+3 stat points available!', style: TextStyle(color: Theme.of(context).colorScheme.secondary)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() => selectedTab = 1); // Switch to profile tab
            },
            child: const Text('DISTRIBUTE POINTS'),
          ),
        ],
      ),
    );
  }

  void _addCustomQuest() {
    final titleController = TextEditingController();
    final descController = TextEditingController();
    int xpReward = 50;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create Custom Quest'),
        content: StatefulBuilder(
          builder: (context, setDialogState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Quest Title'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descController,
                decoration: const InputDecoration(labelText: 'Description'),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('XP Reward: '),
                  Expanded(
                    child: Slider(
                      value: xpReward.toDouble(),
                      min: 10,
                      max: 200,
                      divisions: 19,
                      label: '$xpReward XP',
                      onChanged: (value) => setDialogState(() => xpReward = value.toInt()),
                    ),
                  ),
                  Text('$xpReward'),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (titleController.text.isNotEmpty) {
                setState(() {
                  quests.add(Quest(
                    id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                    title: titleController.text,
                    description: descController.text,
                    xpReward: xpReward,
                    type: QuestType.custom,
                  ));
                });
                _saveData();
                Navigator.pop(context);
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (profile == null) {
      return _buildProfileSetup();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Agent Quest Tracker'),
        backgroundColor: Theme.of(context).primaryColor,
        actions: [
          if (profile!.unassignedStatPoints > 0)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.secondary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${profile!.unassignedStatPoints} points!',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: IndexedStack(
        index: selectedTab,
        children: [
          _buildQuestsTab(),
          _buildProfileTab(),
          _buildHistoryTab(),
          _buildInventoryTab(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: selectedTab,
        onTap: (index) => setState(() => selectedTab = index),
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.list), label: 'Quests'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: 'History'),
          BottomNavigationBarItem(icon: Icon(Icons.inventory), label: 'Inventory'),
        ],
      ),
      floatingActionButton: selectedTab == 0
          ? FloatingActionButton(
              onPressed: _addCustomQuest,
              backgroundColor: Theme.of(context).primaryColor,
              child: const Icon(Icons.add),
            )
          : null,
    );
  }

  Widget _buildQuestsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (profile!.streak > 0)
            Card(
              color: Colors.orange.shade900,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Text('🔥', style: TextStyle(fontSize: 24)),
                    const SizedBox(width: 12),
                    Text(
                      '${profile!.streak} Day Streak!',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          const Text('Active Quests', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          ...quests.where((q) => !q.completed).map(_buildQuestCard),
          if (quests.any((q) => q.completed)) ...[
            const SizedBox(height: 24),
            const Text('Completed', style: TextStyle(fontSize: 20, color: Colors.grey)),
            const SizedBox(height: 12),
            ...quests.where((q) => q.completed).map(_buildQuestCard),
          ],
        ],
      ),
    );
  }

  Widget _buildQuestCard(Quest quest) {
    final bonus = _getArchetypeBonus(quest);
    
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(
          quest.completed ? Icons.check_circle : Icons.circle_outlined,
          color: quest.completed ? Colors.green : Colors.grey,
          size: 32,
        ),
        title: Text(
          quest.title,
          style: TextStyle(
            decoration: quest.completed ? TextDecoration.lineThrough : null,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(quest.description),
            if (bonus > 0 && !quest.completed)
              Text(
                '+$bonus archetype bonus!',
                style: TextStyle(
                  color: Theme.of(context).primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '+${quest.xpReward} XP',
              style: TextStyle(
                color: Theme.of(context).primaryColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (quest.type == QuestType.custom)
              const Icon(Icons.edit, size: 16, color: Colors.grey),
          ],
        ),
        onTap: () => quest.completed ? null : _completeQuest(quest),
        onLongPress: () {
          if (quest.type == QuestType.custom) {
            _showDeleteQuestDialog(quest);
          }
        },
      ),
    );
  }

  void _showDeleteQuestDialog(Quest quest) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Quest?'),
        content: Text('Remove "${quest.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              setState(() => quests.remove(quest));
              _saveData();
              Navigator.pop(context);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        profile!.name,
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Theme.of(context).primaryColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Lv. ${profile!.level}',
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _getArchetypeDisplay(profile!.archetype),
                    style: const TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  LinearProgressIndicator(
                    value: profile!.xpProgress,
                    backgroundColor: Colors.grey[800],
                    minHeight: 10,
                  ),
                  const SizedBox(height: 8),
                  Text('${profile!.xp} / ${profile!.xpForNextLevel} XP'),
                  const SizedBox(height: 8),
                  Text('Total Quests: ${profile!.totalQuestsCompleted}', style: const TextStyle(color: Colors.grey)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (profile!.unassignedStatPoints > 0) ...[
            Card(
              color: Theme.of(context).colorScheme.secondary,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      '${profile!.unassignedStatPoints} Stat Points Available!',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    const Text('Tap the + buttons below to distribute'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          const Text('Stats', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          _buildStatRow('Strength (STR)', profile!.strength, Icons.fitness_center),
          _buildStatRow('Intelligence (INT)', profile!.intelligence, Icons.lightbulb),
          _buildStatRow('Agility (AGI)', profile!.agility, Icons.bolt),
          _buildStatRow('Endurance (END)', profile!.endurance, Icons.shield),
          if (profile!.titles.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text('Titles', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: profile!.titles
                  .map((title) => Chip(
                        label: Text(title),
                        backgroundColor: Colors.orange.shade900,
                      ))
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, int value, IconData icon) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, color: Theme.of(context).primaryColor),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
            Text(
              '$value',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            if (profile!.unassignedStatPoints > 0) ...[
              const SizedBox(width: 12),
              IconButton(
                icon: const Icon(Icons.add_circle, color: Colors.green),
                onPressed: () {
                  setState(() {
                    switch (label) {
                      case 'Strength (STR)':
                        profile!.strength++;
                        break;
                      case 'Intelligence (INT)':
                        profile!.intelligence++;
                        break;
                      case 'Agility (AGI)':
                        profile!.agility++;
                        break;
                      case 'Endurance (END)':
                        profile!.endurance++;
                        break;
                    }
                    profile!.unassignedStatPoints--;
                  });
                  _saveData();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryTab() {
    final completedQuests = quests.where((q) => q.completed && q.completedAt != null).toList();
    completedQuests.sort((a, b) => b.completedAt!.compareTo(a.completedAt!));

    if (completedQuests.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('No completed quests yet', style: TextStyle(color: Colors.grey)),
            SizedBox(height: 8),
            Text('Start grinding to build your history!'),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: completedQuests.length,
      itemBuilder: (context, index) {
        final quest = completedQuests[index];
        final dateStr = DateFormat('MMM d, y - h:mm a').format(quest.completedAt!);
        
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: const Icon(Icons.check_circle, color: Colors.green),
            title: Text(quest.title),
            subtitle: Text(dateStr),
            trailing: Text(
              '+${quest.xpReward} XP',
              style: TextStyle(
                color: Theme.of(context).primaryColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildInventoryTab() {
    if (profile!.inventory.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inventory, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('No loot yet', style: TextStyle(color: Colors.grey)),
            SizedBox(height: 8),
            Text('Complete quests to earn random rewards!'),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 1.2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: profile!.inventory.length,
      itemBuilder: (context, index) {
        final item = profile!.inventory[index];
        return Card(
          color: _getRarityColor(item.rarity),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(item.emoji, style: const TextStyle(fontSize: 48)),
                const SizedBox(height: 8),
                Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  item.description,
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildProfileSetup() {
    final nameController = TextEditingController();
    Archetype selectedArchetype = Archetype.fighter;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Your Agent Profile'),
        backgroundColor: Theme.of(context).primaryColor,
      ),
      body: StatefulBuilder(
        builder: (context, setDialogState) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Agent Name:', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  hintText: 'Enter your agent name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              const Text('Choose Your Archetype:', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  children: Archetype.values.map((arch) => Card(
                    child: RadioListTile<Archetype>(
                      title: Text(_getArchetypeDisplay(arch)),
                      subtitle: Text(_getArchetypeDescription(arch)),
                      value: arch,
                      groupValue: selectedArchetype,
                      onChanged: (value) => setDialogState(() => selectedArchetype = value!),
                    ),
                  )).toList(),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor,
                    padding: const EdgeInsets.all(16),
                  ),
                  onPressed: () {
                    if (nameController.text.isNotEmpty) {
                      setState(() {
                        profile = AgentProfile(
                          name: nameController.text,
                          archetype: selectedArchetype,
                        );
                      });
                      _saveData();
                    }
                  },
                  child: const Text(
                    'START YOUR JOURNEY',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getArchetypeDisplay(Archetype arch) {
    switch (arch) {
      case Archetype.fighter:
        return '🗡️ Fighter';
      case Archetype.mage:
        return '🔮 Mage';
      case Archetype.assassin:
        return '⚡ Assassin';
      case Archetype.tank:
        return '🛡️ Tank';
      case Archetype.healer:
        return '⚕️ Healer';
    }
  }

  String _getArchetypeDescription(Archetype arch) {
    switch (arch) {
      case Archetype.fighter:
        return '+15 XP bonus for completing difficult tasks (60+ XP quests)';
      case Archetype.mage:
        return '+20 XP bonus for learning and study quests';
      case Archetype.assassin:
        return '+10 XP bonus for all quest completions';
      case Archetype.tank:
        return '+5 XP per day of streak (stacks with longer streaks!)';
      case Archetype.healer:
        return '+25 XP bonus for helping others';
    }
  }
}
