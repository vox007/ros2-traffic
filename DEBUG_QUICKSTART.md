# Quick Start: Debug RMF in CLion

## Fast Setup (5 steps)

### 1. Build with Debug Symbols
```bash
cd /home/prdcv211/ROS2/rmf_ros2
./setup_clion.sh
```

### 2. Launch CLion with ROS2 Environment
```bash
./launch_clion.sh
```

Or manually:
```bash
source /opt/ros/humble/setup.bash
source install/setup.bash
clion.sh /home/prdcv211/ROS2/rmf_ros2
```

### 3. Configure CMake in CLion

**Settings → Build, Execution, Deployment → CMake**

Add to **CMake options**:
```
-DCMAKE_PREFIX_PATH=/opt/ros/humble -DCMAKE_BUILD_TYPE=Debug
```

Add to **Environment**:
```
CMAKE_PREFIX_PATH=/opt/ros/humble
AMENT_PREFIX_PATH=/opt/ros/humble
```

Click **Apply** and wait for CMake to reload.

### 4. Create a Debug Configuration

**Run → Edit Configurations → + → CMake Application**

**Example: Debug `full_control` node**

- **Name**: `Debug full_control`
- **Target**: `full_control` (select from dropdown)
- **Executable**: `full_control` (auto-filled)
- **Program arguments**:
  ```
  --ros-args -p fleet_name:=test_fleet -p nav_graph_file:=/path/to/graph.yaml
  ```
  *(Note: You need a valid nav_graph.yaml file)*
- **Working directory**: `/home/prdcv211/ROS2/rmf_ros2`
- **Before launch**: Build (leave default)

Click **Apply**.

### 5. Start Debugging

1. Open `rmf_fleet_adapter/src/full_control/main.cpp`
2. Set a breakpoint at line **1417** (main function):
   - Click in the left gutter next to the line number
3. Click the **Debug** button (bug icon) or press **Shift+F9**
4. Program will pause at your breakpoint
5. Use debug controls:
   - **F8**: Step over
   - **F7**: Step into
   - **Shift+F8**: Step out
   - **F9**: Resume

## Simple Test Without Navigation Graph

If you don't have a navigation graph file, you can test with the **test_read_only_adapter**:

1. Create debug configuration:
   - **Name**: `Debug test_read_only`
   - **Target**: `test_read_only_adapter`
   - **Executable**: `test_read_only_adapter`
   - **Program arguments**: (leave empty or add `--ros-args --log-level debug`)
   - **Working directory**: `/home/prdcv211/ROS2/rmf_ros2`

2. Set breakpoint in:
   - `rmf_fleet_adapter/test/test_read_only_adapter.cpp`

3. Click Debug button

## Available Executables for Debugging

From `rmf_fleet_adapter/CMakeLists.txt`, these targets are available:

### Main Adapters
- **full_control** - Full control fleet adapter (requires nav_graph)
- **read_only** - Read-only fleet adapter (requires nav_graph)
- **read_only_blockade** - Read-only with blockade support

### Utilities
- **mock_traffic_light** - Traffic light simulator
- **lift_supervisor** - Lift coordinator
- **door_supervisor** - Door coordinator
- **robot_state_aggregator** - State aggregation node
- **task_aggregator** - Task coordination

### Test/Debug Tools
- **test_read_only_adapter** - Simple test (good for first debug)
- **dump_fleet_states** - Debug tool for fleet states
- **open_lanes** - Lane control utility
- **close_lanes** - Lane control utility
- **interrupt_robot** - Robot interrupt utility

## Key Source Files to Debug

### Fleet Adapter Core
- `rmf_fleet_adapter/src/full_control/main.cpp:1417` - Main entry point
- `rmf_fleet_adapter/src/full_control/main.cpp:156` - FleetDriverRobotCommandHandle class

### Read-Only Adapter
- `rmf_fleet_adapter/src/read_only/main.cpp` - Read-only entry
- `rmf_fleet_adapter/src/read_only/FleetAdapterNode.cpp` - Node implementation

### Test Code
- `rmf_fleet_adapter/test/test_read_only_adapter.cpp` - Simple test

## Common Breakpoint Locations

### full_control/main.cpp
- **Line 1417**: `int main(int argc, char* argv[])` - Entry point
- **Line 1424**: `make_fleet(adapter)` - Fleet initialization
- **Line 1431**: `adapter->start().wait()` - Start adapter

### FleetDriverRobotCommandHandle
- **Line 200**: `follow_new_path()` - Path following
- **Line 319**: `dock()` - Docking operation
- **Line 366**: `update_state()` - State updates

## Troubleshooting

**Problem**: CLion can't find ROS2 headers
- **Solution**: Ensure CLion was launched with ROS2 sourced. Close CLion and use `./launch_clion.sh`

**Problem**: CMake errors about missing packages
- **Solution**: Add `-DCMAKE_PREFIX_PATH=/opt/ros/humble` to CMake options

**Problem**: Executable not found
- **Solution**: Build the project first with `./setup_clion.sh`

**Problem**: Program crashes on start
- **Solution**: Check you provided all required parameters (especially nav_graph_file)

## Next Steps

For complete documentation, see **CLION_DEBUG_SETUP.md**

For parameter examples, see **example_debug_params.yaml**
