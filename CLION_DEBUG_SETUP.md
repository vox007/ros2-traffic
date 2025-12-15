# CLion Debug Setup for RMF ROS2

## Prerequisites
- CLion installed
- ROS 2 Humble installed at `/opt/ros/humble`

## Step 1: Build the Workspace with Debug Symbols

```bash
cd /home/prdcv211/ROS2/rmf_ros2
source /opt/ros/humble/setup.bash
colcon build --cmake-args -DCMAKE_BUILD_TYPE=Debug -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
```

Or use the provided script:
```bash
./setup_clion.sh
```

## Step 2: Launch CLion with ROS2 Environment

**IMPORTANT**: CLion must be launched from a terminal with ROS2 sourced:

```bash
source /opt/ros/humble/setup.bash
source /home/prdcv211/ROS2/rmf_ros2/install/setup.bash
clion.sh
```

Or if you have CLion in a different location:
```bash
source /opt/ros/humble/setup.bash
source /home/prdcv211/ROS2/rmf_ros2/install/setup.bash
/path/to/clion/bin/clion.sh
```

## Step 3: Open Project in CLion

1. In CLion: **File → Open**
2. Navigate to `/home/prdcv211/ROS2/rmf_ros2`
3. Click **OK**
4. CLion will detect CMake project and load it

## Step 4: Configure CMake in CLion

1. Go to **File → Settings → Build, Execution, Deployment → CMake**
2. For the **Debug** profile, set:
   - **Build type**: `Debug`
   - **CMake options**:
     ```
     -DCMAKE_PREFIX_PATH=/opt/ros/humble
     -DCMAKE_BUILD_TYPE=Debug
     ```
   - **Environment**:
     ```
     AMENT_PREFIX_PATH=/opt/ros/humble
     CMAKE_PREFIX_PATH=/opt/ros/humble
     ```

## Step 5: Create Run/Debug Configurations

### Example 1: Debug full_control executable

1. **Run → Edit Configurations**
2. Click **+** → **CMake Application**
3. Configure:
   - **Name**: `full_control_debug`
   - **Target**: `full_control`
   - **Executable**: `install/rmf_fleet_adapter/lib/rmf_fleet_adapter/full_control`
   - **Program arguments**:
     ```
     --ros-args -p fleet_name:=test_fleet -p nav_graph_file:=/path/to/nav_graph.yaml
     ```
   - **Working directory**: `/home/prdcv211/ROS2/rmf_ros2`
   - **Environment variables**: Click **...** and add:
     ```
     AMENT_PREFIX_PATH=/opt/ros/humble:/home/prdcv211/ROS2/rmf_ros2/install
     LD_LIBRARY_PATH=/opt/ros/humble/lib:/home/prdcv211/ROS2/rmf_ros2/install/lib
     PYTHONPATH=/opt/ros/humble/lib/python3.10/site-packages
     ROS_DISTRO=humble
     ROS_VERSION=2
     ```

### Example 2: Debug read_only executable

1. **Run → Edit Configurations**
2. Click **+** → **CMake Application**
3. Configure:
   - **Name**: `read_only_debug`
   - **Target**: `read_only`
   - **Executable**: `install/rmf_fleet_adapter/lib/rmf_fleet_adapter/read_only`
   - **Program arguments**: `--ros-args -p fleet_name:=test_fleet`
   - **Working directory**: `/home/prdcv211/ROS2/rmf_ros2`
   - Environment variables same as above

## Step 6: Set Breakpoints and Debug

1. Open the source file you want to debug (e.g., `rmf_fleet_adapter/src/full_control/main.cpp`)
2. Click in the gutter (left margin) to set breakpoints at desired lines
3. Example breakpoints:
   - Line 1417 (main function start)
   - Line 1431 (adapter->start())
4. Click the **Debug** button (bug icon) or press **Shift+F9**
5. The program will pause at your breakpoints

## Example Executables Available for Debugging

All located in `rmf_fleet_adapter`:

- **full_control** - Full control fleet adapter (main.cpp:1417)
- **read_only** - Read-only fleet adapter
- **mock_traffic_light** - Mock traffic light simulator
- **lift_supervisor** - Lift control supervisor
- **door_supervisor** - Door control supervisor
- **robot_state_aggregator** - Robot state aggregation node

## Quick Debug Commands in CLion

- **F9**: Toggle breakpoint
- **Shift+F9**: Start debugging
- **F8**: Step over
- **F7**: Step into
- **Shift+F8**: Step out
- **Alt+F9**: Run to cursor
- **F9** (during debug): Resume program

## Troubleshooting

### "Cannot find ROS2 packages"
- Ensure you launched CLion from a terminal with ROS2 sourced
- Check CMake options include `-DCMAKE_PREFIX_PATH=/opt/ros/humble`

### "Undefined references during build"
- Source the install workspace: `source install/setup.bash`
- Rebuild: `colcon build --cmake-args -DCMAKE_BUILD_TYPE=Debug`

### "Cannot run executable"
- Make sure LD_LIBRARY_PATH includes ROS2 and install directories
- Check that executable exists in `install/rmf_fleet_adapter/lib/rmf_fleet_adapter/`

## Running with ROS2 Launch Files (Advanced)

To debug nodes launched via ROS2 launch files:

1. Create a **Shell Script** run configuration
2. Set executable to: `/opt/ros/humble/bin/ros2`
3. Program arguments: `launch rmf_fleet_adapter fleet_adapter.launch.xml`
4. Use remote debugging or attach to process

## Notes

- Always build with `-DCMAKE_BUILD_TYPE=Debug` for full debug symbols
- ROS2 environment MUST be sourced before launching CLion
- For best results, close and reopen CLion if you change environment variables
