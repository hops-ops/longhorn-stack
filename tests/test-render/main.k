import models.io.upbound.dev.meta.v1alpha1 as metav1alpha1

# ==============================================================================
# Unit tests for LonghornStack XRD
# ==============================================================================

_items = [
    # ==========================================================================
    # Test 1: minimal claim renders Longhorn V2, storage classes, NodePool,
    # NodeOverlay, and node-prep.
    # ==========================================================================
    metav1alpha1.CompositionTest {
        metadata.name = "minimal-renders-longhorn-v2-stack"
        spec = {
            compositionPath = "apis/longhornstacks/composition.yaml"
            xrdPath = "apis/longhornstacks/definition.yaml"
            timeoutSeconds = 60
            validate = False
            xr = {
                apiVersion = "hops.ops.com.ai/v1alpha1"
                kind = "LonghornStack"
                metadata.name = "test"
                spec.clusterName = "my-cluster"
            }
            assertResources = [
                {
                    apiVersion = "helm.m.crossplane.io/v1beta1"
                    kind = "Release"
                    metadata.name = "test"
                    spec.forProvider = {
                        chart = {
                            name = "longhorn"
                            repository = "https://charts.longhorn.io"
                            # renovate: datasource=helm depName=longhorn registryUrl=https://charts.longhorn.io
                            version = "1.13.1"
                        }
                        namespace = "longhorn-system"
                        values = {
                            persistence = {
                                createStorageClass = False
                                defaultClass = False
                                dataEngine = "v2"
                            }
                            defaultSettings = {
                                v2DataEngine = True
                                deletingConfirmationFlag = True
                                taintToleration = "hops.ops.com.ai/storage=nvme:NoSchedule"
                                systemManagedComponentsNodeSelector = "hops.ops.com.ai/storage:nvme"
                            }
                        }
                    }
                }
                {
                    apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                    kind = "Object"
                    metadata.name = "test-storageclass-v2"
                    spec.forProvider.manifest = {
                        kind = "StorageClass"
                        metadata.name = "longhorn-v2"
                        provisioner = "driver.longhorn.io"
                        parameters = {
                            dataEngine = "v2"
                            diskSelector = "nvme"
                        }
                    }
                }
                {
                    apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                    kind = "Object"
                    metadata.name = "test-storageclass-linked-clone"
                    spec.forProvider.manifest = {
                        kind = "StorageClass"
                        metadata.name = "longhorn-v2-linked-clone"
                        provisioner = "driver.longhorn.io"
                        parameters = {
                            dataEngine = "v2"
                            cloneMode = "linked-clone"
                        }
                    }
                }
                {
                    apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                    kind = "Object"
                    metadata.name = "test-deleting-confirmation"
                    spec.forProvider.manifest = {
                        kind = "Setting"
                        metadata = {
                            name = "deleting-confirmation-flag"
                            namespace = "longhorn-system"
                        }
                        value = "true"
                    }
                }
                {
                    apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                    kind = "Object"
                    metadata.name = "test-volumesnapshotclass"
                    spec.forProvider.manifest = {
                        kind = "VolumeSnapshotClass"
                        metadata.name = "longhorn-snap"
                        driver = "driver.longhorn.io"
                        parameters.type = "snap"
                    }
                }
                {
                    apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                    kind = "Object"
                    metadata.name = "test-nodepool"
                    spec.forProvider.manifest = {
                        kind = "NodePool"
                        metadata.name = "hops-storage"
                        spec.template = {
                            metadata = {
                                annotations = {
                                    "karpenter.sh/do-not-disrupt" = "true"
                                }
                                labels = {
                                    "hops.ops.com.ai/storage" = "nvme"
                                    "hops.ops.com.ai/longhorn" = "v2"
                                }
                            }
                            spec.nodeClassRef = {
                                group = "karpenter.k8s.aws"
                                kind = "EC2NodeClass"
                                name = "hops-storage-nvme"
                            }
                        }
                    }
                }
                {
                    apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                    kind = "Object"
                    metadata.name = "test-nodeoverlay"
                    spec.forProvider.manifest = {
                        kind = "NodeOverlay"
                        spec.capacity = {
                            "hugepages-2Mi" = "2Gi"
                        }
                    }
                }
                {
                    apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                    kind = "Object"
                    metadata.name = "test-node-prep"
                    spec.forProvider.manifest.kind = "DaemonSet"
                }
                {
                    apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                    kind = "Object"
                    metadata.name = "test-node-prep-clusterrole"
                    spec.forProvider.manifest.rules = [
                        {
                            apiGroups = [""]
                            resources = ["nodes"]
                            verbs = ["get", "patch", "update"]
                        }
                        {
                            apiGroups = [""]
                            resources = ["pods"]
                            verbs = ["get", "list", "delete"]
                        }
                        {
                            apiGroups = ["batch"]
                            resources = ["jobs"]
                            verbs = ["get", "list"]
                        }
                        {
                            apiGroups = ["longhorn.io"]
                            resources = ["instancemanagers", "nodes"]
                            verbs = ["get", "list", "patch", "update"]
                        }
                    ]
                }
            ]
        }
    }

    # ==========================================================================
    # Test 2: standard example keeps linked-clone, snapshot class, and amd64
    # NVMe NodePool requirements.
    # ==========================================================================
    metav1alpha1.CompositionTest {
        metadata.name = "standard-amd64-nvme-nodepool"
        spec = {
            compositionPath = "apis/longhornstacks/composition.yaml"
            xrdPath = "apis/longhornstacks/definition.yaml"
            xrPath = "examples/longhornstacks/standard.yaml"
            timeoutSeconds = 60
            validate = False
            assertResources = [
                {
                    apiVersion = "helm.m.crossplane.io/v1beta1"
                    kind = "Release"
                    metadata.name = "longhorn"
                    spec.forProvider.values.defaultSettings = {
                        v2DataEngine = True
                        deletingConfirmationFlag = True
                        taintToleration = "hops.ops.com.ai/storage=nvme:NoSchedule"
                        systemManagedComponentsNodeSelector = "hops.ops.com.ai/storage:nvme"
                    }
                    spec.forProvider.waitTimeout = "35m"
                    spec.providerConfigRef.name = "production-cluster"
                }
                {
                    apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                    kind = "Object"
                    metadata.name = "longhorn-nodepool"
                    spec.forProvider.manifest.spec.template.spec.requirements = [
                        {key = "kubernetes.io/arch", operator = "In", values = ["amd64"]}
                        {key = "kubernetes.io/os", operator = "In", values = ["linux"]}
                        {key = "karpenter.sh/capacity-type", operator = "In", values = ["on-demand"]}
                        {key = "karpenter.k8s.aws/instance-family", operator = "In", values = ["i4i", "i3en", "c6id", "m6id"]}
                        {key = "karpenter.k8s.aws/instance-cpu", operator = "Gte", values = ["4"]}
                    ]
                }
                {
                    apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                    kind = "Object"
                    metadata.name = "longhorn-storageclass-linked-clone"
                    spec.forProvider.manifest.parameters.cloneMode = "linked-clone"
                }
                {
                    apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                    kind = "Object"
                    metadata.name = "longhorn-volumesnapshotclass"
                    spec.forProvider.manifest.parameters.type = "snap"
                }
            ]
        }
    }

    # ==========================================================================
    # Test 3: disabling the NodePool skips NodePool, NodeOverlay, and node-prep
    # while still rendering Longhorn and the storage classes.
    # ==========================================================================
    metav1alpha1.CompositionTest {
        metadata.name = "nodepool-disabled-skips-karpenter-resources"
        spec = {
            compositionPath = "apis/longhornstacks/composition.yaml"
            xrdPath = "apis/longhornstacks/definition.yaml"
            xrPath = "examples/longhornstacks/no-nodepool.yaml"
            timeoutSeconds = 60
            validate = False
            assertResources = [
                {
                    apiVersion = "helm.m.crossplane.io/v1beta1"
                    kind = "Release"
                    metadata.name = "longhorn"
                }
                {
                    apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                    kind = "Object"
                    metadata.name = "longhorn-storageclass-v2"
                }
                {
                    apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                    kind = "Object"
                    metadata.name = "longhorn-storageclass-linked-clone"
                }
                {
                    apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                    kind = "Object"
                    metadata.name = "longhorn-volumesnapshotclass"
                }
            ]
        }
    }

    # ==========================================================================
    # Test 4: replicaCount flows through to both StorageClasses.
    # ==========================================================================
    metav1alpha1.CompositionTest {
        metadata.name = "replica-count-flows-to-storageclasses"
        spec = {
            compositionPath = "apis/longhornstacks/composition.yaml"
            xrdPath = "apis/longhornstacks/definition.yaml"
            timeoutSeconds = 60
            validate = False
            xr = {
                apiVersion = "hops.ops.com.ai/v1alpha1"
                kind = "LonghornStack"
                metadata.name = "replicas"
                spec = {
                    clusterName = "my-cluster"
                    storage.replicaCount = 1
                }
            }
            assertResources = [
                {
                    apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                    kind = "Object"
                    metadata.name = "replicas-storageclass-v2"
                    spec.forProvider.manifest.parameters.numberOfReplicas = "1"
                }
                {
                    apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                    kind = "Object"
                    metadata.name = "replicas-storageclass-linked-clone"
                    spec.forProvider.manifest.parameters = {
                        numberOfReplicas = "1"
                        cloneMode = "linked-clone"
                        dataEngine = "v2"
                    }
                }
            ]
        }
    }

    # ==========================================================================
    # Test 5: Helm values merge keeps V2 enabled when callers add settings.
    # ==========================================================================
    metav1alpha1.CompositionTest {
        metadata.name = "helm-values-merge-keeps-v2"
        spec = {
            compositionPath = "apis/longhornstacks/composition.yaml"
            xrdPath = "apis/longhornstacks/definition.yaml"
            timeoutSeconds = 60
            validate = False
            xr = {
                apiVersion = "hops.ops.com.ai/v1alpha1"
                kind = "LonghornStack"
                metadata.name = "merge"
                spec = {
                    clusterName = "my-cluster"
                    values.defaultSettings.logLevel = "Debug"
                }
            }
            assertResources = [
                {
                    apiVersion = "helm.m.crossplane.io/v1beta1"
                    kind = "Release"
                    metadata.name = "merge"
                    spec.forProvider.values.defaultSettings = {
                        v2DataEngine = True
                        deletingConfirmationFlag = True
                        logLevel = "Debug"
                    }
                }
            ]
        }
    }
]

items = _items
