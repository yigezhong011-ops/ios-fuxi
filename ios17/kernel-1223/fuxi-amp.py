#!/usr/bin/env python3
# 在 xnu-10063 源码副本上做大小核分组。用法: fuxi-amp.py 源码根目录
import sys
r = sys.argv[1]
def edit(f, pairs):
    p = f'{r}/{f}'; s = open(p, encoding='utf-8').read()
    for a, b in pairs:
        if s.count(a) != 1: sys.exit(f'{f}: 锚点 {s.count(a)} 次: {a[:80]!r}')
        s = s.replace(a, b)
    open(p, 'w', encoding='utf-8', newline='\n').write(s)
edit('pexpert/pexpert/arm64/BCM2837.h', [('''#define __ARM_DEBUG__             7
''', '''#define __ARM_DEBUG__             7
/* fuxi: the device tree marks the A510 cores as an E cluster and the rest as a P cluster, scheduled by Edge. */
#define __ARM_AMP__               1
''')])
edit('pexpert/pexpert/arm64/board_config.h', [('''#define MAX_CPUS                       8 /* sheng: SM8550 has eight cores */
#define MAX_CPU_CLUSTERS               1
''', '''#define MAX_CPUS                       8 /* sheng: SM8550 has eight cores */
#define MAX_CPU_CLUSTERS               2 /* fuxi: E (A510) and P */
''')])
edit('osfmk/kern/sched_clutch.c', [('''/*
 * sched_clutch_bucket_group_init()
 *
''', '''#if CONFIG_SCHED_EDGE
/*
 * fuxi, after UniXNU-sheng (zzyf-sheng-amp): no performance controller recommends clusters here, so a thread
 * group starts with its fixed priority to default buckets on the first P cluster and its utility and
 * background buckets on the boot cluster.
 */
static uint32_t
sched_edge_default_preferred_cluster(sched_bucket_t bucket)
{
	if (bucket >= TH_BUCKET_SHARE_UT) {
		return pset0.pset_cluster_id;
	}
	/* The first pset of a cluster takes the cluster ID. */
	const ml_topology_info_t *topology = ml_get_topology_info();
	for (unsigned int i = 0; i < topology->num_clusters; i++) {
		if (topology->clusters[i].cluster_type == CLUSTER_TYPE_P) {
			return (uint32_t)topology->clusters[i].cluster_id;
		}
	}
	return pset0.pset_cluster_id;
}
#endif /* CONFIG_SCHED_EDGE */

/*
 * sched_clutch_bucket_group_init()
 *
'''), ('''	os_atomic_store(&clutch_bucket_group->scbg_preferred_cluster, pset0.pset_cluster_id, relaxed);
''', '''#if CONFIG_SCHED_EDGE
	os_atomic_store(&clutch_bucket_group->scbg_preferred_cluster, sched_edge_default_preferred_cluster(bucket), relaxed);
#else /* CONFIG_SCHED_EDGE */
	os_atomic_store(&clutch_bucket_group->scbg_preferred_cluster, pset0.pset_cluster_id, relaxed);
#endif /* CONFIG_SCHED_EDGE */
'''), ('''	return os_atomic_load(&clutch_bucket_group->scbg_preferred_cluster, relaxed);
''', '''	uint32_t cluster_id = os_atomic_load(&clutch_bucket_group->scbg_preferred_cluster, relaxed);
	/* fuxi: the P pset exists only once its first core registers; until then threads run on the boot pset */
	if (os_atomic_load(&pset_array[cluster_id], acquire) == PROCESSOR_SET_NULL) {
		return pset0.pset_cluster_id;
	}
	return cluster_id;
'''), ('''				/* P->E edge config */
''', '''				/* P->E edge config; fuxi: closed, so P threads neither spill to nor get stolen by the slow E cores */
'''), ('''(sched_clutch_edge){.sce_migration_weight = 64, .sce_migration_allowed = 1, .sce_steal_allowed = 1});
''', '''(sched_clutch_edge){.sce_migration_weight = 0, .sce_migration_allowed = 0, .sce_steal_allowed = 0});
'''), ('''				/* E->P edge config */
				bitmap_set(src_pset->foreign_psets, dst_cluster_id);
				bitmap_clear(src_pset->native_psets, dst_cluster_id);
				sched_edge_config_set(src_cluster_id, dst_cluster_id, (sched_clutch_edge){.sce_migration_weight = 0, .sce_migration_allowed = 0, .sce_steal_allowed = 0});
''', '''				/* E->P edge config; fuxi: an idle P core may steal E work, as no controller moves thread groups */
				bitmap_set(src_pset->foreign_psets, dst_cluster_id);
				bitmap_clear(src_pset->native_psets, dst_cluster_id);
				sched_edge_config_set(src_cluster_id, dst_cluster_id, (sched_clutch_edge){.sce_migration_weight = 64, .sce_migration_allowed = 0, .sce_steal_allowed = 1});
''')])
print('大小核改动已写入')
