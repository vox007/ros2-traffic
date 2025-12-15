# RMF Traffic Quick Reference

## Component at a Glance

```
rmf_traffic_ros2
├── rmf_traffic_schedule          ← Main executable (always running)
├── rmf_traffic_schedule_monitor  ← Health monitor
├── rmf_traffic_blockade          ← Temporary area blocking
└── participant_node              ← Example participant
```

## Key Concepts in 30 Seconds

| Concept | What It Is | Where It Lives |
|---------|------------|----------------|
| **Schedule Database** | Stores all robot trajectories | `Node.cpp:247` |
| **Participant** | A robot registered in the system | Assigned unique ID |
| **Itinerary** | Planned path with timestamps | Published by robots |
| **Mirror** | Local copy of schedule | In fleet adapters |
| **Conflict** | Two robots will collide | Detected in background thread |
| **Negotiation** | Resolving conflicts | Coordinated by ScheduleNode |
| **Query** | Subscribe to schedule region | Registered per participant |

---

## Message Flow Cheat Sheet

### Robot Joins System
```
Robot → /rmf_traffic/register_participant → ScheduleNode
Robot ← Participant ID (e.g., 42) ← ScheduleNode
```

### Robot Plans and Publishes Path
```
Robot → Queries schedule via mirror
Robot → Plans collision-free path
Robot → /rmf_traffic/itinerary_set → ScheduleNode
ScheduleNode → Database updated
ScheduleNode → /rmf_traffic/mirror_update_<id> → All subscribed robots
```

### Conflict Detected
```
ScheduleNode (background thread) → Detects collision
ScheduleNode → /rmf_traffic/negotiation_notice → Conflicting robots
Robots → Generate alternative paths
Robots → /rmf_traffic/negotiation_proposal → ScheduleNode
ScheduleNode → Evaluates all proposals
ScheduleNode → /rmf_traffic/negotiation_conclusion → Robots
Robots → Update itineraries
Robots → /rmf_traffic/negotiation_ack → ScheduleNode
```

---

## Important Topics

### Subscribed by ScheduleNode
| Topic | Message Type | Purpose |
|-------|--------------|---------|
| `/rmf_traffic/itinerary_set` | `ItinerarySet` | Set complete itinerary |
| `/rmf_traffic/itinerary_extend` | `ItineraryExtend` | Add routes |
| `/rmf_traffic/itinerary_delay` | `ItineraryDelay` | Report delay |
| `/rmf_traffic/itinerary_reached` | `ItineraryReached` | Checkpoint reached |
| `/rmf_traffic/itinerary_clear` | `ItineraryClear` | Clear itinerary |
| `/rmf_traffic/negotiation_proposal` | `NegotiationProposal` | Conflict proposal |
| `/rmf_traffic/negotiation_ack` | `NegotiationAck` | Acknowledge conclusion |
| `/rmf_traffic/negotiation_refusal` | `NegotiationRefusal` | Refuse negotiation |
| `/rmf_traffic/negotiation_rejection` | `NegotiationRejection` | Reject proposal |
| `/rmf_traffic/negotiation_forfeit` | `NegotiationForfeit` | Give up |

### Published by ScheduleNode
| Topic | Message Type | Purpose |
|-------|--------------|---------|
| `/rmf_traffic/mirror_update_<id>` | `MirrorUpdate` | Schedule updates |
| `/rmf_traffic/schedule_inconsistency` | `ScheduleInconsistency` | Warnings |
| `/rmf_traffic/negotiation_notice` | `NegotiationNotice` | Conflict detected |
| `/rmf_traffic/negotiation_conclusion` | `NegotiationConclusion` | Negotiation result |
| `/rmf_traffic/negotiation_states` | `NegotiationStates` | Current negotiations |
| `/rmf_traffic/participants_info` | `ParticipantsInfo` | Registered robots |
| `/rmf_traffic/queries_info` | `ScheduleQueries` | Active queries |

---

## Important Services

| Service | Type | Purpose |
|---------|------|---------|
| `/rmf_traffic/register_participant` | `RegisterParticipant` | Register robot |
| `/rmf_traffic/unregister_participant` | `UnregisterParticipant` | Remove robot |
| `/rmf_traffic/register_query` | `RegisterQuery` | Subscribe to schedule region |
| `/rmf_traffic/request_changes` | `RequestChanges` | Request schedule updates |

---

## Code Locations Cheat Sheet

### Entry Points
```
src/rmf_traffic_schedule/main.cpp:26          - main() entry
src/rmf_traffic_ros2/schedule/Node.cpp:1679   - make_node()
```

### Core Setup
```
Node.cpp:154-193   - Constructor (no automatic setup)
Node.cpp:199-223   - Constructor (automatic setup)
Node.cpp:249-290   - setup() - initializes everything
```

### Services Setup
```
Node.cpp:293-309   - setup_query_services()
Node.cpp:312-329   - setup_participant_services()
Node.cpp:332-341   - setup_changes_services()
```

### Topics Setup
```
Node.cpp:344-395   - setup_itinerary_topics()
Node.cpp:398-404   - setup_incosistency_pub()
Node.cpp:407-622   - setup_conflict_topics_and_thread()
```

### Itinerary Handling
```
Node.cpp:1089-1111 - itinerary_set()
Node.cpp:1114-1134 - itinerary_extend()
Node.cpp:1137-1194 - itinerary_delay()
Node.cpp:1197-1216 - itinerary_reached()
Node.cpp:1219-1236 - itinerary_clear()
```

### Participant Management
```
Node.cpp:912-955   - register_participant()
Node.cpp:958-1008  - unregister_participant()
Node.cpp:1011-1026 - broadcast_participants()
```

### Conflict Detection
```
Node.cpp:78-149    - get_conflicts() - main detection algorithm
Node.cpp:472-622   - Background conflict checking thread
```

### Negotiation Handling
```
Node.cpp:1406-1425 - receive_conclusion_ack()
Node.cpp:1428-1432 - receive_refusal()
Node.cpp:1435-1454 - refuse()
Node.cpp:1457-1550 - receive_proposal()
Node.cpp:1553-1598 - receive_rejection()
Node.cpp:1601-1659 - receive_forfeit()
```

### Mirror Updates
```
Node.cpp:1290-1341 - update_mirrors() - Called every 10ms
Node.cpp:1344-1363 - update_query() - Sends patches to mirrors
```

### Periodic Maintenance
```
Node.cpp:625-629   - setup_cull_timer()
Node.cpp:830-890   - cull() - Clean up old data
Node.cpp:801-827   - cleanup_queries()
```

---

## Data Structures

### ScheduleNode Key Members
```cpp
// Database
std::shared_ptr<rmf_traffic::schedule::Database> database;
std::mutex database_mutex;

// Participant registry
std::shared_ptr<ParticipantRegistry> participant_registry;

// Queries
QueryInfoMap registered_queries;  // Map<query_id, QueryInfo>

// Conflicts
ConflictRecord active_conflicts;
std::mutex active_conflicts_mutex;
std::thread conflict_check_thread;
std::condition_variable conflict_check_cv;
```

### QueryInfo Structure
```cpp
struct QueryInfo {
  rmf_traffic::schedule::Query query;
  MirrorUpdateTopicPublisher publisher;
  VersionOpt last_checked_version;
  VersionOpt last_sent_version;
  std::chrono::steady_clock::time_point last_registration_time;
  std::unordered_set<VersionOpt> remediation_requests;
};
```

### ConflictRecord Key Methods
```cpp
std::optional<Entry> insert(...)    // Start new negotiation
OpenNegotiation* negotiation(...)   // Get negotiation by version
void conclude(...)                  // Finish negotiation
void refuse(...)                    // Abort negotiation
void acknowledge(...)               // Participant acks conclusion
void check(...)                     // Check if update resolves conflict
```

---

## Timers & Threads

| Component | Frequency | Purpose | Location |
|-----------|-----------|---------|----------|
| `mirror_update_timer` | 10ms | Push schedule updates to mirrors | `Node.cpp:177` |
| `query_cleanup_timer` | 5 min | Remove unused queries | `Node.cpp:141` |
| `cull_timer` | 1 min | Clean up old data | `Node.cpp:628` |
| `conflict_check_thread` | Continuous | Detect conflicts | `Node.cpp:472` |

---

## Debugging Commands

### Monitor Schedule Activity
```bash
# See all registered participants
ros2 topic echo /rmf_traffic/participants_info --once

# Watch for conflicts
ros2 topic echo /rmf_traffic/negotiation_notice

# Watch negotiation progress
ros2 topic echo /rmf_traffic/negotiation_states

# Monitor itinerary updates
ros2 topic echo /rmf_traffic/itinerary_set
```

### Test Registration
```bash
# Register a test participant
ros2 service call /rmf_traffic/register_participant \
  rmf_traffic_msgs/srv/RegisterParticipant \
  "{description: {
    name: 'test_robot',
    owner: 'test_fleet',
    responsive_wait: true,
    responsive: true
  }}"
```

### Check Schedule Version
```bash
# The mirror update topics show current version
ros2 topic echo /rmf_traffic/mirror_update_0 --once
```

---

## Common Debugging Breakpoints

```cpp
// Understand startup
src/rmf_traffic_schedule/main.cpp:26
Node.cpp:249   // setup() begins

// Understand registration
Node.cpp:912   // register_participant()

// Understand itinerary updates
Node.cpp:1089  // itinerary_set()
Node.cpp:1095  // database->set()

// Understand conflict detection
Node.cpp:479   // Conflict thread loop
Node.cpp:550   // get_conflicts()
Node.cpp:137   // Actual collision check
Node.cpp:617   // Publish ConflictNotice

// Understand negotiation
Node.cpp:1457  // receive_proposal()
Node.cpp:1509  // evaluate()
Node.cpp:1528  // Publish conclusion
```

---

## Lifecycle Summary

### Startup (10 steps)
1. `rclcpp::init()`
2. `make_node()` → Create ScheduleNode
3. Load participant registry from disk
4. Setup redundancy (heartbeat)
5. Create services (register, unregister, query)
6. Create itinerary topic subscribers
7. Create negotiation topic publishers/subscribers
8. **Start conflict detection thread**
9. Start timers (mirror update, cleanup, cull)
10. `rclcpp::spin()` → Run forever

### Operation
- Listen for itinerary updates → Update database
- Conflict thread checks every update → Detect collisions
- If conflict → Start negotiation
- Receive proposals → Evaluate → Publish conclusion
- Every 10ms → Push schedule updates to mirrors
- Every 1 min → Cull old data
- Every 5 min → Cleanup unused queries

### Shutdown (4 steps)
1. `rclcpp::shutdown()` called
2. Set `conflict_check_quit = true`
3. Join conflict thread
4. Destructor cleans up

---

## Path Planning (Important!)

**Path planning does NOT happen in rmf_traffic_ros2!**

It happens in the **`rmf_traffic`** library (different repository).

**What rmf_traffic_ros2 provides**:
- Schedule database (what to avoid)
- ROS2 interface to query schedule
- Conflict detection
- Negotiation coordination

**What rmf_traffic provides**:
- `rmf_traffic::agv::Planner` - Path planning algorithm
- `rmf_traffic::DetectConflict` - Collision checking
- `rmf_traffic::schedule::Negotiation` - Negotiation logic

**Where planning is used**:
- In `rmf_fleet_adapter` - Fleet adapters plan paths
- Uses `rmf_traffic::agv::Planner`
- Queries schedule from `rmf_traffic_ros2`

---

## Quick Mental Model

Think of `rmf_traffic_ros2` as:

**Air Traffic Control** for robots:
- 📡 **Schedule Database** = Flight plans database
- 🔍 **Conflict Detector** = Radar checking for collisions
- 🤝 **Negotiator** = Resolves conflicts between flights
- 📢 **Mirror Updates** = Broadcasts schedule to all aircraft

**NOT** the route planner itself - that's in `rmf_traffic`!

---

## File Organization

```
rmf_traffic_ros2/
├── src/
│   ├── rmf_traffic_schedule/
│   │   └── main.cpp                    ← Schedule node entry point
│   ├── rmf_traffic_schedule_monitor/
│   │   └── main.cpp                    ← Monitor node
│   ├── rmf_traffic_blockade/
│   │   └── main.cpp                    ← Blockade manager
│   └── rmf_traffic_ros2/
│       ├── schedule/
│       │   ├── Node.cpp                ← Core schedule logic ⭐
│       │   ├── internal_Node.hpp       ← ScheduleNode class def ⭐
│       │   ├── NegotiationRoom.cpp     ← Negotiation handling
│       │   ├── ParticipantRegistry.cpp ← Participant management
│       │   └── ...
│       ├── geometry/
│       │   └── ...                     ← Shape conversions
│       └── blockade/
│           └── ...                     ← Blockade logic
├── include/
│   └── rmf_traffic_ros2/
│       ├── schedule/
│       │   ├── Node.hpp                ← Public API
│       │   ├── Writer.hpp              ← Itinerary publisher
│       │   ├── MirrorManager.hpp       ← Mirror subscriber
│       │   └── ...
│       └── ...
└── examples/
    └── participant_node.cpp            ← Example participant
```

---

## Further Reading

1. **RMF Traffic Deep Dive**: `RMF_TRAFFIC_DEEP_DIVE.md` (complete guide)
2. **Learning Path**: `LEARNING_PATH.md` (newcomer guide)
3. **Debug Setup**: `CLION_DEBUG_SETUP.md` (debugging guide)
4. **Quick Start**: `DEBUG_QUICKSTART.md` (5-step quick start)

---

**Remember**:
- Schedule node is **always running**
- Conflict detection is **background thread**
- Negotiation is **distributed** (no central authority decides)
- Path planning happens in **`rmf_traffic`**, not here!
