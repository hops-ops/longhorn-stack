### What's changed in v0.1.0

* :  (by @patrickleet)

* feat: Longhorn V2 SPDK stack for NVMe Karpenter nodes (#1) (by @patrickleet)

  * feat: add Longhorn V2 NVMe storage stack

  Install Longhorn 1.13.1 with the V2 SPDK data engine, compose V2 and
  linked-clone StorageClasses plus a VolumeSnapshotClass, and provision
  amd64 NVMe Karpenter nodes for copy-on-write Postgres branching.

  Co-authored-by: Patrick Lee Scott <pat@patscott.io>

  * fix: track KCL model symlinks for CI tests

  CI could not resolve tests/*/model because the generated models
  directory was gitignored. Track the same model -> ../../.up/kcl/models
  symlinks used by the other hops-ops stacks so render and e2e tests
  can load the KCL schemas.

  Co-authored-by: Patrick Lee Scott <pat@patscott.io>

  * test: document unset instanceStorePolicy in Longhorn e2e

  The AWS e2e job failed while installing the Crossplane CLI, before the
  test ran. Retrigger CI and record that hops-storage-nvme must keep raw
  NVMe devices for Longhorn V2 block disks.

  Co-authored-by: Patrick Lee Scott <pat@patscott.io>

  * ci: fall back to hops-test e2e network when repo vars are unset

  The new longhorn-stack repository has empty ADMIN_ROLE_ARN and
  PRIVATE_SUBNET_ID_* Actions variables, so the EKSCluster XR was
  rejected with an empty Fargate subnet ID. Prefer the vars when set
  and otherwise use the same hops-test values as the other stacks.

  Co-authored-by: Patrick Lee Scott <pat@patscott.io>

  * fix: omit Karpenter-restricted nodepool label from NodePool template

  Karpenter rejects NodePool creates that set karpenter.sh/nodepool on
  spec.template.metadata.labels. That blocked storage node provisioning
  and left the Longhorn Helm release unready in the AWS e2e.

  Co-authored-by: Patrick Lee Scott <pat@patscott.io>

  * fix: allow Longhorn uninstall and delete the namespace last

  Helm uninstall failed to finish namespace cleanup because
  deleting-confirmation-flag stayed false and the namespace was deleted
  while Longhorn was still uninstalling. Set the flag, keep deletion
  Usages after resources become unready, and remove the namespace last.

  Co-authored-by: Patrick Lee Scott <pat@patscott.io>

  * fix: keep storage nodes until Longhorn uninstall finishes

  The Helm uninstall hook stayed in progress because Karpenter could
  consolidate empty storage nodes, and deletion Usages were gated on a
  Helm revision that disappeared during reconcile errors.

  Co-authored-by: Patrick Lee Scott <pat@patscott.io>

  * fix: clear stuck V2 pods during Longhorn uninstall

  The Helm uninstall Job stayed InProgress after storage nodes were kept.
  Node-prep now force-deletes Longhorn pods that remain Terminating and
  clears V2 finalizers if uninstall is still running, and its RBAC stays
  until the DaemonSet is gone.

  Co-authored-by: Patrick Lee Scott <pat@patscott.io>

  * ci: re-run e2e after Karpenter chart pull hit ECR rate limits

  The previous run never installed Karpenter because public.ecr.aws
  returned 429 for 69 minutes, so NodePool CRDs never appeared.

  Co-authored-by: Patrick Lee Scott <pat@patscott.io>

  * fix: poll Longhorn uninstall instead of sleeping through it

  The node-prep uninstall helper slept for an hour whenever the uninstall
  Job was absent, so it missed the Job's 15 minute deadline. It also used
  GNU date -d, which BusyBox rejects on alpine/k8s, so stuck Terminating
  pods were never force-deleted. Poll every 15 seconds, parse RFC3339
  timestamps with BusyBox date, and wait 35m for the Helm uninstall retry.

  Co-authored-by: Patrick Lee Scott <pat@patscott.io>

  * fix: register NVMe disks and tolerate storage node taints

  alpine/k8s has no lsblk, so node-prep skipped disk registration. Discover
  instance-store devices with the host lsblk and fail if discovery fails.
  Set Longhorn taint-toleration and the system-managed node selector so CSI
  and instance-manager pods can run on the tainted storage NodePool.
  Also give each Helm Release a stack-scoped name, keep uninstall cleanup
  limited to an active Job and deleting objects, and apply the other
  composition review fixes.

  Co-authored-by: Patrick Lee Scott <pat@patscott.io>

  * fix: drop the Longhorn Setting that blocks namespace deletion

  Helm uninstall removes the Longhorn CRDs, so the composed
  deleting-confirmation Setting can no longer be observed or deleted.
  The namespace Usage then waits forever. The chart already sets
  deletingConfirmationFlag, so the Setting Object is unnecessary.

  Co-authored-by: Patrick Lee Scott <pat@patscott.io>

  ---------

  Co-authored-by: Cursor Agent <cursoragent@cursor.com>


