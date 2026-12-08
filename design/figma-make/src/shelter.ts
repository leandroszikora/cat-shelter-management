export const DEFAULT_MIN_VOLUNTEERS=2
export const periods=['shifts.period.morning','shifts.period.afternoon']
export const routines=[['personal.responsibilities.refreshFoodWater','personal.responsibilities.cleanTrays'],['personal.responsibilities.serveMeal','personal.responsibilities.checkWaterTrays']]

export type Duty='catCare'|'cleaning'|'adoptions'|'feeding'
export type Person={id:string; name:string; duty:Duty; isDelegate:boolean}
export const people:Person[]=[
 {id:'p1',name:'Alex Demo',duty:'catCare',isDelegate:true},
 {id:'p2',name:'Berta Demo',duty:'cleaning',isDelegate:false},
 {id:'p3',name:'Carles Demo',duty:'adoptions',isDelegate:false},
 {id:'p4',name:'Dani Demo',duty:'feeding',isDelegate:false},
 {id:'p5',name:'Elena Demo',duty:'catCare',isDelegate:true},
]
export const peopleById=new Map(people.map(person=>[person.id,person]))

export type Shift={date:string; period:number; start:string; end:string; memberIds:string[]; minVolunteers:number; extras:string; cats:string}
export const shiftKey=(date:string,period:number)=>`${date}/${period}`
export function covered(shift:Shift){
 const members=[...new Set(shift.memberIds)].flatMap(id=>peopleById.get(id)??[])
 return members.length>=shift.minVolunteers&&members.some(person=>person.isDelegate)
}
export function defaultShift(date:string,period:number):Shift{
 return {date,period,start:period?'18:00':'10:00',end:period?'20:30':'12:30',memberIds:[],minVolunteers:DEFAULT_MIN_VOLUNTEERS,extras:'',cats:''}
}
