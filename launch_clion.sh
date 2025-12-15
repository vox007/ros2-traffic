#!/bin/bash

# Launch CLion with proper ROS2 environment for debugging
# This script ensures all ROS2 environment variables are set before starting CLion

echo "==================================================================="
echo "Launching CLion with ROS2 Humble environment"
echo "==================================================================="

# Source ROS2 Humble
echo "Sourcing ROS2 Humble..."
source /opt/ros/humble/setup.bash

# Check if workspace is built
if [ -d "/home/prdcv211/ROS2/rmf_ros2/install" ]; then
    echo "Sourcing workspace install..."
    source /home/prdcv211/ROS2/rmf_ros2/install/setup.bash
else
    echo "WARNING: Workspace not built yet. Run ./setup_clion.sh first."
    echo "Continuing with base ROS2 environment only..."
fi

# Set additional environment variables
export CMAKE_PREFIX_PATH=/opt/ros/humble:$CMAKE_PREFIX_PATH
export ROS_DISTRO=humble
export ROS_VERSION=2

# Print environment info
echo ""
echo "Environment configured:"
echo "  ROS_DISTRO: $ROS_DISTRO"
echo "  ROS_VERSION: $ROS_VERSION"
echo "  AMENT_PREFIX_PATH: $AMENT_PREFIX_PATH"
echo ""

# Try to find CLion executable
CLION_PATHS=(
    "/snap/clion/current/bin/clion.sh"
    "/opt/clion/bin/clion.sh"
    "$HOME/.local/share/JetBrains/Toolbox/apps/CLion/ch-0/*/bin/clion.sh"
    "/usr/local/bin/clion"
)

CLION_FOUND=false

for path in "${CLION_PATHS[@]}"; do
    # Expand glob patterns
    for expanded_path in $path; do
        if [ -f "$expanded_path" ]; then
            echo "Found CLion at: $expanded_path"
            echo "Launching CLion..."
            echo "==================================================================="
            "$expanded_path" /home/prdcv211/ROS2/rmf_ros2 &
            CLION_FOUND=true
            break 2
        fi
    done
done

if [ "$CLION_FOUND" = false ]; then
    echo "ERROR: Could not find CLion executable."
    echo "Please specify the path to CLion manually:"
    echo ""
    echo "  source /opt/ros/humble/setup.bash"
    echo "  /path/to/clion.sh /home/prdcv211/ROS2/rmf_ros2"
    echo ""
    echo "Common CLion locations:"
    echo "  - /snap/clion/current/bin/clion.sh"
    echo "  - /opt/clion/bin/clion.sh"
    echo "  - ~/.local/share/JetBrains/Toolbox/apps/CLion/ch-0/<version>/bin/clion.sh"
    exit 1
fi

echo ""
echo "CLion is launching in the background..."
echo "Once CLion opens, check the documentation in CLION_DEBUG_SETUP.md"
