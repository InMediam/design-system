import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogProps,
  DialogTitle,
  DialogTrigger,
} from '@inmediam/ui'
import { Button } from '@inmediam/ui'
import { Label } from '@inmediam/ui'
import { Input } from '@inmediam/ui'
import { Meta, StoryObj } from '@storybook/react-vite'
import { useState } from 'react'

export default {
  title: 'Dialogs/Dialog',
} as Meta<DialogProps>

export const Primary: StoryObj<DialogProps> = {
  args: {},
  render: () => {
    return (
      <Dialog>
        <DialogTrigger asChild>
          <Button variant="outline">Edit Profile</Button>
        </DialogTrigger>
        <DialogContent className="sm:max-w-[425px]">
          <DialogHeader>
            <DialogTitle>Edit profile</DialogTitle>
            <DialogDescription>
              Make changes to your profile here. Click save when you&apos;re
              done.
            </DialogDescription>
          </DialogHeader>
          <div className="grid gap-4 py-4">
            <div className="grid grid-cols-4 items-center gap-4">
              <Label htmlFor="name" className="text-right">
                Name
              </Label>
              <Input
                id="name"
                defaultValue="Douglas Duarte"
                className="col-span-3"
              />
            </div>
            <div className="grid grid-cols-4 items-center gap-4">
              <Label htmlFor="username" className="text-right">
                Username
              </Label>
              <Input
                id="username"
                defaultValue="@duarteDouglas"
                className="col-span-3"
              />
            </div>
          </div>
          <DialogFooter>
            <Button type="submit">Save changes</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    )
  },
}

const HeightChangeDialog = () => {
  const [view, setView] = useState<'details' | 'confirm'>('details')

  return (
    <Dialog onOpenChange={() => setView('details')}>
      <DialogTrigger asChild>
        <Button variant="outline">Open dialog</Button>
      </DialogTrigger>
      <DialogContent className="sm:max-w-[425px]">
        {view === 'details' && (
          <>
            <DialogHeader>
              <DialogTitle>Tenant details</DialogTitle>
              <DialogDescription>
                The box animates its height when the content swaps.
              </DialogDescription>
            </DialogHeader>
            <div className="grid gap-4 py-4">
              {['Name', 'Email', 'Phone', 'Document', 'Address'].map(
                (field) => (
                  <div className="grid gap-2" key={field}>
                    <Label htmlFor={field}>{field}</Label>
                    <Input id={field} />
                  </div>
                ),
              )}
            </div>
            <DialogFooter>
              <Button variant="destructive" onClick={() => setView('confirm')}>
                Remove tenant
              </Button>
            </DialogFooter>
          </>
        )}
        {view === 'confirm' && (
          <>
            <DialogHeader>
              <DialogTitle>Remove tenant?</DialogTitle>
              <DialogDescription>
                This action cannot be undone.
              </DialogDescription>
            </DialogHeader>
            <DialogFooter>
              <Button variant="outline" onClick={() => setView('details')}>
                Back
              </Button>
            </DialogFooter>
          </>
        )}
      </DialogContent>
    </Dialog>
  )
}

export const HeightChange: StoryObj<DialogProps> = {
  render: () => <HeightChangeDialog />,
}
