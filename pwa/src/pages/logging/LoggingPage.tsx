
import { QuickLogInterface } from '@/components/QuickLogging/QuickLogInterface';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';

export default function LoggingPage() {
  return (
    <div className="max-w-4xl mx-auto space-y-8 animate-fade-in">
      <div className="text-center space-y-4">
        <h1 className="text-4xl font-bold tracking-tight">Quick Log</h1>
        <p className="text-lg text-muted-foreground max-w-2xl mx-auto">
          Track your metrics instantly with our intelligent logging interface
        </p>
      </div>

      <QuickLogInterface 
        onEntryCreated={(entry) => {
          console.log('Entry created:', entry);
        }}
      />

      <div className="grid gap-6 md:grid-cols-3">
        <Card className="card-hover shadow-soft">
          <CardHeader className="pb-4">
            <div className="w-12 h-12 rounded-xl bg-primary/10 flex items-center justify-center mb-4">
              <svg className="w-6 h-6 text-primary" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M13 10V3L4 14h7v7l9-11h-7z" />
              </svg>
            </div>
            <CardTitle className="text-lg">Quick Actions</CardTitle>
          </CardHeader>
          <CardContent>
            <p className="text-sm text-muted-foreground">
              Tap on your favorite metrics for instant logging with just one click
            </p>
          </CardContent>
        </Card>

        <Card className="card-hover shadow-soft">
          <CardHeader className="pb-4">
            <div className="w-12 h-12 rounded-xl bg-primary/10 flex items-center justify-center mb-4">
              <svg className="w-6 h-6 text-primary" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M19 11a7 7 0 01-7 7m0 0a7 7 0 01-7-7m7 7v4m0 0H8m4 0h4m-4-8a3 3 0 01-3-3V5a3 3 0 116 0v6a3 3 0 01-3 3z" />
              </svg>
            </div>
            <CardTitle className="text-lg">Voice Input</CardTitle>
          </CardHeader>
          <CardContent>
            <p className="text-sm text-muted-foreground">
              Speak naturally and let AI intelligently parse and log your data
            </p>
          </CardContent>
        </Card>

        <Card className="card-hover shadow-soft">
          <CardHeader className="pb-4">
            <div className="w-12 h-12 rounded-xl bg-primary/10 flex items-center justify-center mb-4">
              <svg className="w-6 h-6 text-primary" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" />
              </svg>
            </div>
            <CardTitle className="text-lg">Manual Entry</CardTitle>
          </CardHeader>
          <CardContent>
            <p className="text-sm text-muted-foreground">
              Select any metric and enter precise values with detailed notes
            </p>
          </CardContent>
        </Card>
      </div>
    </div>
  );
}