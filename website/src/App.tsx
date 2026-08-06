import { SiteHeader } from './components/SiteHeader'
import { Hero } from './components/Hero'
import { Footprints } from './components/Footprints'
import { AiStory } from './components/AiStory'
import { Memories } from './components/Memories'
import { RecommendCities } from './components/RecommendCities'
import { SiteFooter } from './components/SiteFooter'

export default function App() {
  return (
    <div className="site">
      <SiteHeader />
      <main>
        <Hero />
        <Footprints />
        <AiStory />
        <Memories />
        <RecommendCities />
      </main>
      <SiteFooter />
    </div>
  )
}
