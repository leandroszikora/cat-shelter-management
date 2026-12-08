import {useEffect,useRef,useState} from 'react'
import {useTranslation} from 'react-i18next'
import './i18n'
import {covered,defaultShift,DEFAULT_MIN_VOLUNTEERS,people,peopleById,periods,routines,shiftKey,type Duty,type Shift} from './shelter'

const paths: Record<string,string> = {calendar:'M4 6h16v14H4z M8 3v6 M16 3v6 M4 11h16', team:'M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2 M17 15a4 4 0 0 1 5 4v2 M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8 M17 3a4 4 0 0 1 0 8', clock:'M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20 M12 6v6l4 2', paw:'M6 8a2 3 0 1 0 0-6 2 3 0 0 0 0 6 M15 8a2 3 0 1 0 0-6 2 3 0 0 0 0 6 M2 13a2 3 0 1 0 0-6 2 3 0 0 0 0 6 M20 13a2 3 0 1 0 0-6 2 3 0 0 0 0 6 M5 19c0-3 4-7 6-7s6 4 6 7c0 4-4 1-6 1s-6 3-6-1', plus:'M12 5v14 M5 12h14',left:'m15 6-6 6 6 6',right:'m9 6 6 6-6 6',flag:'M5 22V3m0 1h14l-3 5 3 5H5'}
function Icon({name}:{name:string}){return <svg aria-hidden="true" width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.65" strokeLinecap="round" strokeLinejoin="round"><path d={paths[name]}/></svg>}
const dutyTones:Record<Duty,string>={catCare:'tone0',cleaning:'tone1',adoptions:'tone2',feeding:'tone3'}
const today=new Date()
const monday=new Date(today.getFullYear(),today.getMonth(),today.getDate()-((today.getDay()+6)%7))
function dateAt(offset:number){const d=new Date(monday);d.setDate(d.getDate()+offset);return d}
function key(d:Date){return `${d.getFullYear()}-${String(d.getMonth()+1).padStart(2,'0')}-${String(d.getDate()).padStart(2,'0')}`}
const sample=Object.fromEntries(Array.from({length:14},(_,i)=>{
 const d=Math.floor(i/2), period=i%2, date=key(dateAt(d))
 const shift=defaultShift(date,period)
 return [shiftKey(date,period),{...shift,memberIds:[0,6,9,11,13].includes(i)?[i===6?'p3':'p1']:[i%2?'p5':'p1',['p2','p3','p4'][d%3]],cats:({0:'Peach',4:'Nabiu',8:'Boir',10:'Luna'} as Record<number,string>)[i]??'',extras:i===3?'Revisar font':i===8?'Preparar sorral 2':''}]
}))

export default function App() {
 const [view,setView]=useState('schedule'),[week,setWeek]=useState(0),[filter,setFilter]=useState('all'),[shifts,setShifts]=useState<Record<string,Shift>>(sample),[draft,setDraft]=useState<Shift|null>(null)
 const [profile,setProfile]=useState(people[0].id)
 const [error,setError]=useState(false)
 const {t,i18n}=useTranslation()
 const language=i18n.resolvedLanguage??'ca'
 const [layout,setLayout]=useState<'columns'|'responsive'>('responsive')
 const locale=language==='en'?'en-GB':language==='es'?'es-ES':'ca-ES'
 const range=new Intl.DateTimeFormat(locale,{day:'numeric',month:'short',year:'numeric'})
 useEffect(()=>{document.documentElement.lang=language},[language])
 const dialog=useRef<HTMLDialogElement>(null)
 const dates=Array.from({length:7},(_,i)=>dateAt(week*7+i))
 const weekLabel=`${range.format(dates[0])} – ${range.format(dates[6])}`
 const getShift=(date:string,period:number)=>shifts[shiftKey(date,period)]??defaultShift(date,period)
 const weekly=dates.flatMap(d=>periods.map((_,i)=>getShift(key(d),i)))
 const coveredCount=weekly.filter(covered).length
 const assignedToProfile=weekly.filter(shift=>shift.memberIds.includes(profile))
 const volunteerRoster=[...people].sort((a,b)=>a.name.localeCompare(b.name,locale))
 function open(s:Shift){setError(false);setDraft(s);dialog.current?.showModal()}
 const lines=(text:string)=>text.split('\n').map(v=>v.trim()).filter(Boolean)
 return <div className="mx-auto min-h-screen max-w-[1800px] md:flex">
  <aside className="flex flex-col border-b border-line bg-white px-5 pt-[calc(2rem+env(safe-area-inset-top,0px))] pb-5 md:sticky md:top-0 md:h-screen md:w-60 md:shrink-0 md:border-r md:border-b-0 md:py-8">
   <div className="flex items-center gap-3"><div className="rounded-xl bg-brand-peach p-3 text-brand-brown"><Icon name="paw"/></div><div><div className="text-xl font-extrabold tracking-tight">DeGats</div><div className="text-sm text-muted">{t('app.assistant')}</div></div></div>
   <p className="mt-10 mb-3 hidden px-3 text-sm font-semibold text-muted uppercase md:block">{t('app.workspace')}</p>
   <nav aria-label={t('app.workspace')} className="mt-4 flex gap-1 md:mt-0 md:flex-col">{[['schedule','calendar'],['teamDuties','team'],['myShifts','clock']].map(([label,icon])=><button key={label} aria-current={view===label?'page':undefined} onClick={()=>setView(label)} className={`flex min-h-11 items-center gap-3 rounded-lg px-3 text-sm font-semibold ${view===label?'bg-peach-100 text-peach-ink':'text-muted hover:bg-canvas'}`}><Icon name={icon}/>{t(`nav.${label}`)}</button>)}</nav>
   <div className="mt-auto hidden rounded-xl border border-line bg-canvas p-4 md:block"><p className="font-semibold">{t('app.shelterWorkspace')}</p><p className="mt-1 text-sm text-muted">{t('app.demoReset')}</p></div>
  </aside>
  <main className="min-w-0 flex-1 px-4 py-6 sm:px-8 lg:px-10">
   <div className="mb-5 flex items-center justify-between gap-3 flex-wrap"><p className="text-sm font-semibold text-muted">{t('app.workspace')} <span className="mx-2">/</span> <span className="text-ink">{t(`nav.${view}`)}</span></p><div className="flex flex-wrap items-center gap-3"><select className="control" aria-label={t('app.language')} value={language} onChange={e=>void i18n.changeLanguage(e.target.value)}><option value="ca" lang="ca">Català</option><option value="es" lang="es">Castellano</option><option value="en" lang="en">English</option></select><a className="flex min-h-11 items-center text-sm font-semibold text-accent" href="https://www.degats.org/" target="_blank" rel="noreferrer">degats.org ↗</a></div></div>
   <section className="relative isolate overflow-hidden rounded-2xl bg-brand-brown px-6 py-8 text-white sm:px-9 sm:py-10">
    <img src="/shelter-cat.png" alt="" onError={e=>e.currentTarget.hidden=true} className="absolute inset-0 -z-20 h-full w-full object-cover object-[center_47%]" />
    <div className="absolute inset-0 -z-10 bg-gradient-to-r from-hero-shade via-hero-shade/90 to-hero-shade/15"/>
    <p className="mb-3 flex items-center gap-2 text-sm font-bold tracking-widest text-hero-kicker"><Icon name="paw"/> {t('app.brand')}</p>
    <h1 className="text-3xl font-extrabold tracking-tight sm:text-[42px]">{view==='schedule'?t('calendar.title'):t(view)}</h1>
    <p className="mt-3 max-w-80 text-sm leading-relaxed text-hero-copy">{view==='schedule'?t('calendar.description'):view==='myShifts'?t('personal.description'):t('people.description')}</p>
   </section>
   {view==='schedule'?<>
   <section aria-label={t('summary.title')} className="my-6 grid gap-3 sm:grid-cols-3">{[[t('summary.covered'),t('summary.coverageRatio',{count:coveredCount,total:weekly.length}),'calendar'],[t('summary.volunteers'),new Set(weekly.flatMap(s=>s.memberIds)).size,'team'],[t('summary.open'),weekly.length-coveredCount,'flag']].map(([label,n,i])=><div key={label} className="flex items-center gap-4 rounded-xl border border-line bg-white p-4"><span className="rounded-xl bg-peach-100 p-3 text-accent"><Icon name={String(i)}/></span><div><p className="text-sm text-muted">{label}</p><p className="text-2xl font-extrabold tabular-nums">{typeof n==='number'?t('summary.number',{count:n}):n}</p>{i==='calendar'&&<p className="mt-1 text-sm text-muted" aria-live="polite">{weekLabel}</p>}</div></div>)}</section>
   <section aria-label={t('calendar.weekly')} className="overflow-hidden rounded-2xl border border-line bg-white">
    <div className="flex flex-wrap items-center justify-between gap-3 p-4 sm:p-5"><div><h2 className="text-xl font-extrabold">{t('calendar.weekly')}</h2><p className="mt-1 text-sm text-muted">{weekLabel}</p></div><div className="flex flex-wrap items-center gap-2"><button className="control" onClick={()=>setWeek(week-1)} aria-label={t('calendar.previousWeek')}><Icon name="left"/></button><button className="control" onClick={()=>setWeek(0)}>{t('calendar.today')}</button><button className="control" onClick={()=>setWeek(week+1)} aria-label={t('calendar.nextWeek')}><Icon name="right"/></button></div></div>
    <div className="flex flex-wrap items-center justify-between gap-3 border-t border-line px-4 py-3 sm:px-5"><div className="flex flex-wrap gap-2 text-sm">{[['shifts.status.covered','bg-status-covered-bg text-status-covered-text'],['shifts.status.uncovered','bg-status-uncovered-bg text-status-uncovered-text'],['shifts.socialization','bg-socialization-bg text-socialization-text'],['shifts.extras','bg-extras-bg text-extras-text']].map(([label,color])=><span key={label} className={`rounded-full px-3 py-1 font-bold ${color}`}>{t(label)}</span>)}<span className="px-2 py-1">🔑 {t('people.delegate')}</span></div><select aria-label={t('shifts.coverage')} className="control" value={filter} onChange={e=>setFilter(e.target.value)}>{['all','covered','uncovered'].map(v=><option key={v} value={v}>{t(v==='all'?'shifts.all':`shifts.status.${v}`)}</option>)}</select><p className="w-full text-sm text-muted">{t('shifts.coverageRequirement',{count:DEFAULT_MIN_VOLUNTEERS})}</p></div>
    <div className="flex flex-wrap items-center gap-2 border-t border-line px-4 py-3 sm:px-5" role="group" aria-label={t('calendar.view.label')}>
     <span className="mr-1 text-sm font-semibold text-muted">{t('calendar.view.label')}</span>
     {([['responsive','calendar.view.adaptive'],['columns','calendar.view.columns']] as const).map(([value,label])=><button key={value} type="button" aria-pressed={layout===value} className={`control ${layout===value?'!border-selected-border !bg-peach-100 text-peach-ink':''}`} onClick={()=>setLayout(value)}>{t(label)}</button>)}
    </div>
    <div className={layout==='columns'?'overflow-x-auto focus-visible:outline-offset-[-2px]':''} role={layout==='columns'?'region':undefined} aria-label={layout==='columns'?t('calendar.weekly'):undefined} tabIndex={layout==='columns'?0:undefined}>
    <div className={`grid border-t border-line ${layout==='columns'?'min-w-[938px] grid-cols-7':'grid-cols-1 sm:grid-cols-2 xl:grid-cols-7'}`}>{dates.map(d=><section key={key(d)} className={`min-w-0 border-line ${layout==='columns'?'row-span-3 grid grid-rows-subgrid border-r last:border-r-0':'border-b xl:border-r xl:border-b-0 xl:last:border-r-0'}`}>
     <div className={`flex items-center gap-2 border-b border-line px-3 py-3 ${key(d)===key(today)?'bg-today-bg':'bg-calendar-heading-bg'}`}><span className="text-sm font-semibold">{d.toLocaleDateString(locale,{weekday:'short'})}</span><span className={`grid h-7 w-7 place-items-center rounded-full text-sm font-bold ${key(d)===key(today)?'bg-brand-orange text-white':''}`}>{d.getDate()}</span></div>
     {periods.map((p,i)=>{const shift=getShift(key(d),i), ok=covered(shift), status=ok?'covered':'uncovered';return <div key={p} className="border-b border-line p-2">
      <p className="mb-1 px-1 text-sm font-bold text-muted">{t(p)}</p>
      {(filter==='all'||filter===status)&&<button type="button" aria-label={`${t('shifts.editor.title')}: ${d.toLocaleDateString(locale,{weekday:'long',day:'numeric',month:'long'})} · ${t(p)} · ${t(`shifts.status.${status}`)}`} onClick={()=>open(shift)} className={`grid w-full min-w-0 gap-2 rounded-lg border p-2 text-left text-sm wrap-anywhere ${ok?'border-status-covered-border bg-status-covered-bg text-status-covered-text':'border-status-uncovered-border bg-status-uncovered-bg text-status-uncovered-text'}`}>
       <strong className="tabular-nums">{shift.start}–{shift.end}</strong><span className="font-extrabold">{t(`shifts.status.${status}`)}</span>
       <span className="grid gap-1">{shift.memberIds.length?shift.memberIds.map(id=><span key={id}>{peopleById.get(id)?.name}{peopleById.get(id)?.isDelegate&&<span role="img" aria-label={t('people.delegate')}> 🔑</span>}</span>):t('shifts.unassigned')}</span>
       {lines(shift.extras).length>0&&<span className="grid gap-1 rounded-md bg-extras-bg p-2 text-extras-text"><strong>{t('shifts.extras')}</strong>{lines(shift.extras).map((v,j)=><span key={j}>{v}</span>)}</span>}
       {lines(shift.cats).length>0&&<span className="grid gap-1 rounded-md bg-socialization-bg p-2 text-socialization-text"><strong className="flex flex-wrap items-center gap-1"><Icon name="paw"/>{t('shifts.socialization')}</strong>{lines(shift.cats).map((v,j)=><span key={j}>{v}</span>)}</span>}
      </button>}
     </div>})}
    </section>)}</div></div>
   </section></>:view==='myShifts'?<div className="mt-6 grid gap-5">
    <section className="rounded-2xl border border-line bg-white p-5">
     <div className="flex flex-wrap items-start justify-between gap-4"><div><h2 className="text-xl font-extrabold">{t('nav.myShifts')}</h2><p className="mt-1 text-sm text-muted">{t('personal.demoNotice')}</p></div><label className="grid gap-1 text-sm font-semibold">{t('personal.profile')}<select className="control" value={profile} onChange={e=>setProfile(e.target.value)}>{people.map(({id,name})=><option key={id} value={id}>{name}</option>)}</select></label></div>
     <div className="mt-4 flex flex-wrap items-center justify-between gap-3 border-y border-line py-3"><p className="text-sm font-semibold">{range.format(dates[0])} – {range.format(dates[6])}</p><div className="flex gap-2"><button className="control" onClick={()=>setWeek(week-1)} aria-label={t('calendar.previousWeek')}><Icon name="left"/></button><button className="control" onClick={()=>setWeek(0)}>{t('calendar.today')}</button><button className="control" onClick={()=>setWeek(week+1)} aria-label={t('calendar.nextWeek')}><Icon name="right"/></button></div></div>
     <p className="mt-4 text-sm font-bold" aria-live="polite">{t('personal.count',{name:peopleById.get(profile)?.name,count:assignedToProfile.length})}</p>
     {assignedToProfile.length?<ul className="divide-y divide-line">{assignedToProfile.map(s=><li key={shiftKey(s.date,s.period)} className="grid gap-2 py-4 text-sm"><div className="flex flex-wrap items-center gap-x-3 gap-y-1"><strong>{new Date(`${s.date}T12:00:00`).toLocaleDateString(locale,{weekday:'long',day:'numeric',month:'long'})}</strong><span>{t(periods[s.period])} · {s.start}–{s.end}</span><span className={`rounded-full px-2 py-1 font-bold ${covered(s)?'bg-status-covered-bg text-status-covered-text':'bg-status-uncovered-bg text-status-uncovered-text'}`}>{t(covered(s)?'shifts.status.covered':'shifts.status.uncovered')}</span></div>{lines(s.extras).length>0&&<p className="whitespace-pre-line wrap-anywhere"><strong>{t('shifts.extras')}: </strong>{s.extras}</p>}{lines(s.cats).length>0&&<p className="flex flex-wrap items-center gap-2 text-socialization-text"><Icon name="paw"/><strong>{t('shifts.socialization')}:</strong><span className="wrap-anywhere">{lines(s.cats).join(', ')}</span></p>}</li>)}</ul>:<p className="mt-4 text-sm text-muted">{t('personal.empty')}</p>}
    </section>
    <section className="rounded-2xl border border-line bg-white p-5"><h2 className="text-xl font-extrabold">{t('personal.responsibilities.title')}</h2><p className="mt-1 text-sm text-muted">{t('personal.responsibilities.sample')}</p><div className="my-4 grid gap-3 sm:grid-cols-2">{routines.map((items,i)=><div key={i} className="rounded-xl border border-line bg-canvas p-4"><h3 className="font-extrabold">{t(periods[i])}</h3><ul className="mt-2 list-disc space-y-1 pl-5 text-sm">{items.map(item=><li key={item}>{t(item)}</li>)}</ul></div>)}</div><div className="flex flex-wrap items-center gap-2 border-t border-line pt-4 text-sm"><strong>{t('personal.responsibilities.guide')}</strong><span className="rounded-full bg-peach-100 px-3 py-1 text-badge-brown">{t('personal.responsibilities.pending')}</span></div></section>
   </div>:<section className="mt-6 rounded-2xl border border-line bg-white p-5"><h2 className="text-xl font-extrabold">{t('people.roster')}</h2><p className="mt-1 text-sm text-muted">{t('people.rosterDescription')}</p><div className="mt-4 divide-y divide-line">{volunteerRoster.map(({id,name,duty,isDelegate})=><div key={id} className="flex flex-wrap items-center justify-between gap-3 py-3"><div className="flex items-center gap-3"><span className="grid h-10 w-10 place-items-center rounded-full bg-peach-100 font-bold">{name.split(' ').map(n=>n[0]).join('')}</span><strong>{name}{isDelegate&&<span role="img" aria-label={t('people.delegate')}> 🔑</span>}</strong></div><span className={`rounded-full px-3 py-1 text-sm ${dutyTones[duty]}`}>{t(`people.duties.${duty}`)}</span></div>)}</div></section>}
   <footer className="py-5 text-sm text-muted">{t('app.footer')}</footer>
  </main>
  <dialog ref={dialog} aria-labelledby="editor-title" onClose={()=>setDraft(null)} className="m-auto max-h-[90dvh] w-[calc(100%-2rem)] max-w-lg overflow-auto rounded-2xl border border-line bg-white p-6 text-ink shadow-xl backdrop:bg-black/45">
   {draft&&<form className="grid gap-3" onSubmit={e=>{e.preventDefault();if(draft.end<=draft.start){setError(true);return}setShifts(prev=>({...prev,[shiftKey(draft.date,draft.period)]:draft}));dialog.current?.close()}}>
    <h2 id="editor-title" className="text-xl font-extrabold">{t('shifts.editor.title')} · {t(periods[draft.period])}</h2><p className="text-sm text-muted">{range.format(new Date(`${draft.date}T12:00:00`))}</p>
    <div className="grid grid-cols-2 gap-3"><label>{t('shifts.editor.start')}<input autoFocus required type="time" value={draft.start} onChange={e=>{setError(false);setDraft({...draft,start:e.target.value})}}/></label><label>{t('shifts.editor.end')}<input required type="time" value={draft.end} onChange={e=>{setError(false);setDraft({...draft,end:e.target.value})}}/></label></div>
    {error&&<p role="alert" className="text-sm font-bold text-accent">{t('shifts.editor.invalidEnd')}</p>}
    <fieldset className="rounded-lg border border-line px-3"><legend className="px-1 font-bold">{t('people.volunteer')}</legend>{people.map(({id,name,isDelegate})=><label key={id} style={{display:'flex'}} className="min-h-11 items-center gap-2"><input style={{width:'1rem',minHeight:'1rem'}} type="checkbox" checked={draft.memberIds.includes(id)} onChange={e=>setDraft({...draft,memberIds:e.target.checked?[...draft.memberIds,id]:draft.memberIds.filter(v=>v!==id)})}/>{name}{isDelegate&&<span role="img" aria-label={t('people.delegate')}>🔑</span>}</label>)}</fieldset>
    <label>{t('shifts.extras')}<textarea className="rounded-lg border border-line p-2" rows={2} value={draft.extras} onChange={e=>setDraft({...draft,extras:e.target.value})}/></label>
    <label>{t('shifts.socialization')}<textarea className="rounded-lg border border-line p-2" rows={2} placeholder={t('shifts.editor.catPlaceholder')} value={draft.cats} onChange={e=>setDraft({...draft,cats:e.target.value})}/></label>
    <div className="flex justify-end gap-2"><button type="button" className="control" onClick={()=>dialog.current?.close()}>{t('common.cancel')}</button><button className="primary">{t('shifts.editor.save')}</button></div>
   </form>}
  </dialog>
 </div>
}
