# ROS 2 Jazzy dev image for ORB-SLAM3 (aarch64 / Ubuntu Noble)
FROM ros:jazzy-ros-base-noble

ENV DEBIAN_FRONTEND=noninteractive
ENV ROS_DISTRO=jazzy

SHELL ["/bin/bash", "-c"]

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential cmake git wget ca-certificates \
    libopencv-dev libeigen3-dev \
    libboost-all-dev libssl-dev \
    libglew-dev libglfw3-dev \
    libegl1-mesa-dev libwayland-dev libxkbcommon-dev \
    wayland-protocols pkg-config \
    python3-numpy libpython3-dev python3-opencv python3-pip xvfb \
    tmux \
    && rm -rf /var/lib/apt/lists/* \
    && pip3 install --break-system-packages --no-deps rosbags apsw lz4 ruamel.yaml typing_extensions zstandard

# Pangolin (visualization dependency for ORB-SLAM3)
RUN git clone --depth 1 --branch v0.9 https://github.com/stevenlovegrove/Pangolin.git /opt/Pangolin \
    && cmake -B /opt/Pangolin/build -S /opt/Pangolin \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX=/usr/local \
    && cmake --build /opt/Pangolin/build -j"$(nproc)" \
    && cmake --install /opt/Pangolin/build \
    && rm -rf /opt/Pangolin/build

COPY scripts/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

WORKDIR /workspace

ENTRYPOINT ["/entrypoint.sh"]
CMD ["bash"]
