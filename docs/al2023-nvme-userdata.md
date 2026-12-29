# AL2023 NVMe node userData for Longhorn V2

Apply this `userData` on the `hops-storage-nvme` `EC2NodeClass` from
`hops-ops/aws-eks-cluster`. Karpenter merges the shell script with the AL2023
`NodeConfig` bootstrap. Allocate hugepages in userData so kubelet advertises
`hugepages-2Mi` before Longhorn V2 instance-manager pods schedule.

Leave `instanceStorePolicy` unset. RAID0 hides the raw NVMe devices that
Longhorn V2 registers as block disks.

Enable the Karpenter NodeOverlay feature gate on the cluster:

```yaml
karpenter:
  values:
    settings:
      featureGates:
        nodeOverlay: true
  nodeClasses:
    storageNvme:
      enabled: true
      name: hops-storage-nvme
      amiFamily: AL2023
      amiSelectorTerms:
      - alias: al2023@latest
      userData: |
        MIME-Version: 1.0
        Content-Type: multipart/mixed; boundary="HOPSNODE"

        --HOPSNODE
        Content-Type: text/x-shellscript; charset="us-ascii"

        #!/bin/bash
        set -euxo pipefail

        dnf install -y iscsi-initiator-utils nvme-cli
        systemctl enable --now iscsid

        modprobe nvme_tcp || true
        modprobe vfio_pci || true
        modprobe uio_pci_generic || true
        cat >/etc/modules-load.d/longhorn-v2.conf <<'EOF'
        nvme_tcp
        vfio_pci
        uio_pci_generic
        EOF

        echo 1024 > /sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages
        sysctl -w vm.nr_hugepages=1024
        cat >/etc/sysctl.d/99-longhorn-hugepages.conf <<'EOF'
        vm.nr_hugepages = 1024
        EOF

        --HOPSNODE--
```

Longhorn V2 also expects Linux kernel 6.7 or later. Prefer the current AL2023
AMI alias and confirm `uname -r` on a storage node after it joins.
