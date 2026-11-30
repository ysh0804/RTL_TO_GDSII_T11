gds flatglob *__fill_*
gds read results/pipeline_top.gds
load pipeline_top
select top cell
extract no all
extract do local
extract unique
extract all
ext2spice lvs
ext2spice -o results/pipeline_top.lvs.spice
quit -noprompt
