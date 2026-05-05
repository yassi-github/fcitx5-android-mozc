#!/bin/bash

set -ue

dockerfile=$1
tag=${dockerfile##*.}
ubuntu_archive_mirror=${2:-http://archive.ubuntu.com/ubuntu/}

cd plugin/mozc/src/main/cpp/fcitx5-mozc
if [[ ! -e build/data_manager/oss/mozc_data.inc ]]; then
  git apply --directory=protobuf patches/protobuf.patch
  mkdir -p build/data_manager/oss
  curl -LO --output-dir build/data_manager/oss https://github.com/fcitx-contrib/fcitx5-mozc/releases/download/latest/mozc_data.inc
fi
cd -

docker build -t fcitx5-mozc-builder:${tag} -f Dockerfile.${tag} --build-arg UBUNTU_ARCHIVE_MIRROR="${ubuntu_archive_mirror}" .
cachedir=${HOME}/.cache/fcitx5-mozc-builder-${tag}
if [[ ! -e ${cachedir} ]]; then
  id=$(docker create fcitx5-mozc-builder:${tag})
  sudo rm -rf ${cachedir}
  mkdir -p ${cachedir}
  docker export ${id} -o ${cachedir}/rootfs.tar
  docker rm -f ${id} &>/dev/null
  cd ${cachedir}
  tar xf rootfs.tar
  rm rootfs.tar
  cd - &>/dev/null
fi
id=$(docker run -d -v ${cachedir}/home/user:/home/user -v ${PWD}:/build -w /build fcitx5-mozc-builder:${tag} tail -f /dev/null)
docker exec -it ${id} ./gradlew :app:assembleDebug --no-daemon \
  && docker exec -it ${id} ./gradlew plugin:mozc:assembleDebug --no-daemon \
  && docker exec -it ${id} ls app/build/outputs/apk/debug/ plugin/mozc/build/outputs/apk/debug/
