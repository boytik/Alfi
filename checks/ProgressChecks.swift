var record = Record()
for d in [1,1,2,3] {record.complete(day: d,right: true)}
assert(record.streak(3)==3 && record.streak(4)==3 && record.streak(5)==0)
record.complete(day: 6,right: false, challenge: true)
assert(record.daily.isEmpty)
for _ in 0..<3 {record.complete(day: 6,right: true, challenge: true)}
assert(record.daily.count==1 && record.correct==5 && record.best==3 && record.streak(6)==1)
let restored = try JSONDecoder().decode(Record.self,from: JSONEncoder().encode(record))
assert(restored.correct==5)
for t in 0..<3 {for l in 0..<3 {for s in 0..<1000 {
let x = Exercise(seed:s,topic:t,level:l)
assert(x.low > 0 && x.high > x.low && x.options.filter{$0==x.answer}.count==1)
}}}
print("Record + 9000 exercises passed")
