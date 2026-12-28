# longhorn-stack

Installs [Longhorn](https://longhorn.io/) v1.13+ with the **V2 SPDK data engine**
on NVMe-backed Karpenter nodes and composes the storage classes that
`psql-stack` uses for copy-on-write Postgres branching.

**API group:** `hops.ops.com.ai`

## What it creates

| Resource | When | Purpose |
|---|---|---|
| Namespace `longhorn-system` | Always | Longhorn and node-prep live here |
| Karpenter `NodePool` | `nodePool.enabled` (default) | amd64 NVMe instance-store nodes on `hops-storage-nvme`, annotated `karpenter.sh/do-not-disrupt` so uninstall can finish |
| Karpenter `NodeOverlay` | NodePool + `nodeOverlay.enabled` | Advertises `hugepages-2Mi: 2Gi` to Karpenter |
| Node-prep DaemonSet | NodePool + `nodePrep.enabled` | Kernel modules, hugepages, V2 block-disk registration, and a 15s uninstall poll that force-deletes V2 pods stuck Terminating |
| Longhorn Helm release | Always | Chart `1.13.1` from `https://charts.longhorn.io` with `v2DataEngine: true` and `deletingConfirmationFlag: true` |
| Setting `deleting-confirmation-flag` | Always | Allows Longhorn Helm uninstall and namespace cleanup |
| StorageClass `longhorn-v2` | Always | `driver.longhorn.io`, `dataEngine: v2` |
| StorageClass `longhorn-v2-linked-clone` | Always | `cloneMode: linked-clone` for zero-copy PVC clones |
| VolumeSnapshotClass `longhorn-snap` | Always | `driver.longhorn.io`, `type: snap` |

CSI `snapshot.storage.k8s.io` CRDs and `snapshot-controller` come from
[`volume-snapshot-stack`](https://github.com/hops-ops/volume-snapshot-stack).
This chart sets `persistence.createStorageClass: false` and does not install
those CRDs.

## Prerequisites

1. [`aws-eks-cluster`](https://github.com/hops-ops/aws-eks-cluster) with
   `karpenter.nodeClasses.storageNvme.enabled: true`.
2. AL2023 `userData` on that `EC2NodeClass` for `iscsi-initiator-utils`,
   `nvme_tcp` / `vfio_pci` / `uio_pci_generic`, and 1024×2Mi hugepages.
   See [docs/al2023-nvme-userdata.md](docs/al2023-nvme-userdata.md).
3. Karpenter `settings.featureGates.nodeOverlay: true` so the NodeOverlay is
   honored during scale-from-zero.
4. [`volume-snapshot-stack`](https://github.com/hops-ops/volume-snapshot-stack)
   on the same cluster before VolumeSnapshots are created.
5. Leave `instanceStorePolicy` unset on `hops-storage-nvme` so raw NVMe
   devices remain available as Longhorn V2 block disks.

Storage nodes are tainted `hops.ops.com.ai/storage=nvme:NoSchedule`. Workloads
that mount Longhorn volumes, including Postgres, must tolerate that taint and
should schedule onto the storage NodePool so the CSI plugin is local.

arm64 NVMe families are excluded. Longhorn v1.13 has a known ARM64 SPDK
multi-core NVMe block-disk stuck-I/O limitation.

## Usage

```yaml
apiVersion: hops.ops.com.ai/v1alpha1
kind: LonghornStack
metadata:
  name: longhorn
  namespace: default
spec:
  clusterName: my-cluster
```

`psql-stack` can read:

- `status.ready`
- `status.storageClassName`
- `status.linkedCloneStorageClassName`
- `status.volumeSnapshotClassName`
- `status.diskSelector`
- `status.nodePoolName`

Linked clones use `cloneMode: linked-clone` on a V2 volume. Replica counts on
the clone cannot exceed the source, and each clone replica stays on the same
node and disk as a source replica.

## Spec reference

| Field | Default | Description |
|---|---|---|
| `clusterName` | required | Target cluster; default ProviderConfig name |
| `namespace` | `longhorn-system` | Helm release namespace |
| `chartVersion` | `1.13.1` | Longhorn chart version |
| `storage.replicaCount` | `3` | `numberOfReplicas` on both StorageClasses |
| `storage.storageClassName` | `longhorn-v2` | Default V2 StorageClass |
| `storage.linkedCloneStorageClassName` | `longhorn-v2-linked-clone` | Linked-clone StorageClass |
| `storage.volumeSnapshotClassName` | `longhorn-snap` | VolumeSnapshotClass |
| `storage.diskSelector` | `nvme` | Disk tag registered by node-prep |
| `nodePool.enabled` | `true` | Compose the storage NodePool |
| `nodePool.nodeClassName` | `hops-storage-nvme` | EC2NodeClass from aws-eks-cluster |
| `nodePool.instanceFamilies` | `i4i`, `i3en`, `c6id`, `m6id` | amd64 NVMe families |
| `nodePool.architecture` | `amd64` | arm64 is rejected |
| `nodeOverlay.hugepages2Mi` | `2Gi` | Simulated hugepage capacity |
| `nodePrep.hugepages.count` | `1024` | 2Mi pages expected on each node |

## Status

```yaml
status:
  ready: true
  storageClassName: longhorn-v2
  linkedCloneStorageClassName: longhorn-v2-linked-clone
  volumeSnapshotClassName: longhorn-snap
  namespace: longhorn-system
  releaseName: longhorn
  chartVersion: 1.13.1
  diskSelector: nvme
  nodePoolName: hops-storage
  nodeClassName: hops-storage-nvme
  longhorn:
    ready: true
    namespace: longhorn-system
    releaseName: longhorn
```

## Development

```bash
make render
make validate
make test
```

## License

Apache-2.0
