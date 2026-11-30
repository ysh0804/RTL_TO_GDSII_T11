set gds results/pipeline_top.gds
set top pipeline_top
set report reports/7_magic_drc.rpt

gds flatglob *__fill_*
gds read $gds
load $top
select top cell
drc euclidean on
drc style drc(full)
drc check
drc catchup

set fh [open $report w]
puts $fh "Magic DRC - $top - drc(full) - [tech name]"
puts $fh "GDS: $gds"
set total 0
foreach {why boxes} [drc listall why] {
    puts $fh "RULE: $why"
    foreach b $boxes {
        puts $fh "    $b"
        incr total
    }
}
puts $fh "TOTAL DRC VIOLATIONS: $total"
close $fh
puts "MAGIC_DRC_TOTAL $total"
quit -noprompt
